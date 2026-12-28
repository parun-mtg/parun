{-# LANGUAGE Safe #-}

-- The CR 613 layer system: gathering continuous effects, ordering them by
-- layer, timestamp and dependency, and applying them over the base view from
-- Parun.Engine.Projection.View. Text-changing rewrites are
-- Parun.Engine.Projection.Rewrite. Both siblings are imported by callers under
-- the same Projection alias.
module Parun.Engine.Projection where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Graph as Graph
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Loyalty as LoyaltyAbility
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.Projection.Rewrite as Rewrite
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.RuleAbilities as RuleAbilities.Engine
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Sector as Sector
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilitySticker as AbilitySticker
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryOrigin as EntryOrigin
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.FullText as FullText
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LentCards as LentCards
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.NameInsertion as NameInsertion
import qualified Parun.Types.NameSource as NameSource
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PowerToughnessSticker as PowerToughnessSticker
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementProvenance as ReplacementProvenance
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpEvent as TurnUpEvent
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- CR 613.1: the layer a modification applies in. A classification, never the
-- modification's identity.
layer :: Rewrite.Modification -> Layer.Layer
layer m = case m of
  Modification.GainKeyword _ -> Layer.Ability
  -- The keyword it hands out is materialised in applyModification, but the ARM
  -- is an ability-adding effect wherever it is classified (CR 613.1f).
  Modification.GainKeywordAtManaCost _ -> Layer.Ability
  -- CR 613.1f, not layer 4: CR 702.5a makes enchant a static ABILITY, so
  -- granting one is an ability-adding effect however much the clause it comes
  -- from ("becomes an Aura enchantment with enchant creature") also changes
  -- types.
  Modification.GainEnchant _ -> Layer.Ability
  Modification.LoseEnchant _ -> Layer.Ability
  Modification.GainCastingPermission _ -> Layer.Ability
  Modification.GainAbility _ -> Layer.Ability
  Modification.GainAbilitiesOfSource _ -> Layer.Ability
  Modification.GainKeywordsAmong {} -> Layer.Ability
  Modification.GainCardAbilities _ -> Layer.Ability
  Modification.GainLentKeyword _ -> Layer.Ability
  Modification.GainAbilitiesOfStickers _ -> Layer.Ability
  Modification.LoseAllAbilities _ -> Layer.Ability
  -- CR 613.1f again, and the same layer as the wipe above: what differs is the
  -- SCOPE of the removal, never when it applies.
  Modification.LoseNamedAbility _ -> Layer.Ability
  -- CR 613.1f a third time: the removal that names a rule-702 keyword sits in
  -- the same layer as the grant it undoes, so CR 613.7's timestamp is the only
  -- thing that decides which of the two the object ends up with.
  Modification.LoseKeyword _ -> Layer.Ability
  -- CR 613.1f a fourth time: what a removal NAMES -- an instance, a family or
  -- nothing at all -- changes its scope and never its layer.
  Modification.LoseKeywordFamily _ -> Layer.Ability
  Modification.CantHaveKeyword _ -> Layer.Ability
  Modification.SetBasePowerToughness {} -> Layer.SetPT
  Modification.ModifyPowerToughness {} -> Layer.ModifyPT
  Modification.LandSubtype {} -> Layer.Type
  Modification.ChosenSubtype {} -> Layer.Type
  Modification.CreatureSubtype {} -> Layer.Type
  Modification.AddEverySubtype _ -> Layer.Type
  -- CR 613.1d. Proved by the
  -- a-later-urborg-makes-a-named-land-a-swamp-again scenario: a later Urborg,
  -- Tomb of Yawgmoth makes a land Alpine Moon named a Swamp again, so a
  -- swampwalker can't be blocked.
  Modification.LoseEverySubtype _ -> Layer.Type
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> Layer.Type
  -- CR 613.1d, and a regression fence rather than a proved behaviour: no board
  -- orders a Subtype against an effect in another layer, so answering
  -- Layer.Ability here leaves the scenarios and the projection specs green
  -- (mutated 2026-10-27).
  Modification.Subtype {} -> Layer.Type
  -- CR 613.1d, the same fence: no board orders Haunted Plate Mail's removal
  -- against an effect in another layer.
  Modification.RemoveSubtype _ -> Layer.Type
  Modification.CardType {} -> Layer.Type
  Modification.LoseCardType _ -> Layer.Type
  Modification.AddSupertype _ -> Layer.Type
  Modification.RemoveSupertype _ -> Layer.Type
  Modification.ChangeWord {} -> Layer.Text
  Modification.ChosenColorWord -> Layer.Text
  -- CR 613.1c: CR 612.5 is a text-changing effect, so it shares layer 3 with
  -- the word swap above. Answering any other layer leaves the suite
  -- green, since nothing else in this unit reads the layer directly.
  Modification.ExchangeTextBoxes -> Layer.Text
  Modification.AddNamesMatching _ -> Layer.Text
  Modification.SetName _ -> Layer.Text
  Modification.InsertNameWords _ -> Layer.Text
  Modification.HasFullText _ -> Layer.Text
  Modification.SetController _ -> Layer.Control
  Modification.SetControllerToSource _ -> Layer.Control
  Modification.Colors {} -> Layer.Color
  Modification.ChosenColor _ -> Layer.Color
  Modification.SwitchPowerToughness -> Layer.SwitchPT
  Modification.AssignCombatDamage _ -> Layer.Rules
  -- CR 613.11, the sibling above's layer: a rules change, not an ability.
  Modification.AssignCombatDamageAs {} -> Layer.Rules
  -- CR 613.1f, GainKeyword's arm: no rule 613 sublayer is CR 702.184c's or
  -- 702.179d's own, so this joins the other ability-shaping grants at layer 6.
  -- Nothing else in the layer system reads or writes PC.controllerGrants, so
  -- ordering against a P/T or type-changing modification never bites.
  Modification.GrantsController _ -> Layer.Ability
  -- CR 613.11, AssignCombatDamage's layer: how a cost counts the creature, a
  -- rules change and not a characteristic.
  Modification.TapsCounting {} -> Layer.Rules
  -- No CR 613.1 layer: intensity is not a characteristic (CR 109.3), so it
  -- applies after every layer, with CR 613.11's rules-modifying effects.
  Modification.Intensify _ -> Layer.Rules
  Modification.LoyaltyIsToughness -> Layer.Rules
  Modification.NotesExiled -> Layer.Rules
  Modification.LethalDamage _ -> Layer.Rules
  -- CR 613.11: goaded is a designation (CR 701.15b), a rules change and not a
  -- characteristic.
  Modification.Goaded _ -> Layer.Rules

-- | CR 113.11: is `keyword` one an object barred from these can't have?
barred :: Set.Set (KeywordDesignator.KeywordDesignator Keyword.Type.Keyword) -> Keyword.Type.Keyword -> Bool
barred designators keyword = Foldable.any (\x -> Keyword.designates x keyword) designators

-- | CR 113.11: the objects among `oids` a continuous effect a resolving spell
-- or ability creates applies this part to. A keyword grant skips each object
-- that can't have the keyword now, for good.
admitting :: GameState.GameState -> Modification.Modification ability -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
admitting gs m oids = case m of
  Modification.GainKeyword k -> filter (\oid -> not (barred (PC.barredKeywords (project oid gs)) k)) oids
  -- Unproven: no board bars a keyword Quicksilver Elemental borrows.
  Modification.GainLentKeyword lent -> filter (\oid -> not (barred (PC.barredKeywords (project oid gs)) (LentKeyword.keyword lent))) oids
  _ -> oids

-- CR 612.1: the word swaps a modification makes, read off its SOURCE where the
-- word written is that source's choice. ChosenColorWord is every other colour
-- word mapped to the chosen one (CR 612.2's family), so one swap's result is
-- never another's word and the list may apply in any order.
wordSwapsOf :: ObjectId.ObjectId -> GameState.GameState -> Modification.Modification ability -> [ChangeWord.ChangeWord]
wordSwapsOf src gs m = case m of
  Modification.ChangeWord swap -> [swap]
  Modification.ChosenColorWord -> case fmap Set.toList (Game.currentChoice Chosen.Colors src gs) of
    Just [chosen] -> fmap (\c -> ChangeWord.MkChangeWord (TextWord.ColorWord c) (TextWord.ColorWord chosen)) (filter (\c -> c /= chosen) [minBound .. maxBound])
    _ -> []
  _ -> []

-- A `keepingKeywords` that takes whole each keyword `taken` admits.
unlessTaken :: (Keyword.Type.Keyword -> Bool) -> Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword
unlessTaken taken keyword = if taken keyword then Nothing else Just keyword

-- CR 612.1 / 612.2: a text-changing effect's swaps, applied to the subtype words
-- in the type line, the rules text, the keywords (CR 702.14a) and the CDA (CR
-- 208.2a / 604.3), and to the colour words in the rules text and keywords.
-- applyModification's two word-swap arms, where the rest of the story is told.
applyWordSwaps :: [ChangeWord.ChangeWord] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applyWordSwaps swaps pc =
  let pairs = fmap (\c -> (ChangeWord.from c, ChangeWord.to c)) swaps
      keywords = Map.mapKeysWith (+) (WordSwap.rewriteKeyword pairs) (PC.keywords pc)
      -- Each keyword now worded otherwise than printed, under its present words.
      reworded =
        Map.filter
          (not . Map.null)
          (Map.mapWithKey Map.delete (Map.mapKeysWith (Map.unionWith (+)) (WordSwap.rewriteKeyword pairs) (Keyword.wordings (PC.rewordedKeywords pc) (PC.keywords pc))))
      pc2 =
        pc
          { PC.keywords = keywords,
            -- Only the copiable ones (Face.lentKeywords) are here yet: layer 6
            -- lends the rest after this layer (CR 612.3). The scenario
            -- artificial-evolution-rewrites-the-book-of-vile-darkness-s-vecna-s-lent-champion
            -- proves it.
            PC.lentKeywords = fmap (\lent -> lent {LentKeyword.keyword = WordSwap.rewriteKeyword pairs (LentKeyword.keyword lent)}) (PC.lentKeywords pc),
            PC.activatedAbilities = fmap (Rewrite.rewriteActivatedAbility pairs) (PC.activatedAbilities pc),
            PC.triggeredAbilities = fmap (Rewrite.rewriteTriggeredAbility pairs) (PC.triggeredAbilities pc),
            PC.delayedAbilities = fmap (Rewrite.rewriteTriggeredAbility pairs) (PC.delayedAbilities pc),
            PC.replacementEffects = fmap (Rewrite.rewritePrintedReplacement pairs) (PC.replacementEffects pc),
            PC.characteristicPT = fmap (Rewrite.rewriteCharacteristicPT pairs) (PC.characteristicPT pc),
            PC.staticAbilities = fmap (Rewrite.rewriteStaticAbility pairs) (PC.staticAbilities pc),
            PC.playerAbilities = fmap (Rewrite.rewritePlayerStaticAbility pairs) (PC.playerAbilities pc),
            PC.ruleAbilities = Rewrite.rewriteRuleAbilities pairs (PC.ruleAbilities pc),
            PC.wordChanges = PC.wordChanges pc <> swaps,
            PC.textChangedKeywords = keywords,
            PC.rewordedKeywords = reworded
          }
      swapSubtype types (from, to) = case (from, to) of
        (TextWord.SubtypeWord old, TextWord.SubtypeWord new)
          | Set.member old types -> Set.insert new (Set.delete old types)
        _ -> types
   in pc2 {PC.subtypes = Foldable.foldl' swapSubtype (PC.subtypes pc2) pairs}

-- The frame a gathered effect's modification reads its filters in: `src`'s,
-- reaching `oid`.
--
-- CR 201.2a / 613.1f: the source's names as this layer stands, off the
-- same running board the candidates are read from (withCharacteristicsOf
-- cannot reach inside the fold), for Filter.Shares Name Source: Marvin,
-- Murderous Mimic's lenders. The scenarios under
-- data/scenarios/marvin-murderous-mimic prove the copied and the Spy
-- Kit-named source.
-- Count.withSourceSlot binds CR 113.7's source slot, which a static
-- ability's quantity reads its host through.
--
-- CR 508.5a: for a source with no attack of its own, the defending player
-- is determined for each attacking creature the effect applies to
-- (Snowblind). data/scenarios/snowblind-counts-the-defending-players-snow-lands-while-the-creature-attacks.json
-- proves it.
modificationContext :: Count.ViewOf -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Filter.Context
modificationContext viewOf src gs oid =
  let framed = Count.withSourceSlot (SourceContext.sourceContext viewOf gs (View.controllerOf src gs) src)
   in framed
        { Filter.sourceNames = foldMap Filter.names (viewOf src),
          Filter.defendingPlayers = case Filter.defendingPlayers framed of
            [] -> Maybe.maybeToList (Defender.defendingPlayerOf (const viewOf) oid gs)
            own -> own
        }

-- Apply one modification to characteristics-in-progress. P/T quantities are
-- evaluated against the CURRENT state (CR 611.3a); Resolve freezes a
-- resolution's effects to literals (CR 608.2h / 611.2d), so this is the
-- identity on them. CR 109.5: a static ability's perspective is its SOURCE's
-- controller, so `src` supplies both that and the InSlot binding source. A CDA
-- instead builds its context from the object's own controller
-- (applyCharacteristicPT, CR 604.3a(3)). `unitTypes` is CR 205.3d's
-- whole-effect answer (see correspondsTo): the card types the effect this
-- modification is a part of leaves the object with, computed by the caller over
-- the whole unit before any of it is applied (cardTypesAfter). Every
-- correspondence question below asks it rather than the fold's running value.
-- `stamp` is that effect's CR 613.7 timestamp, which a granted player ability
-- carries out of the fold (CR 613.7a).
-- `affected` is the set of the effect this modification is a part of, which says
-- whether a granted static or rules ability is a stored grant's.
-- `lenderOf` answers a static lend's lender (Modification.GainCardAbilities) as
-- this layer stands, off `resolve`'s running board. Lazy, and every other arm
-- ignores it.
applyModification :: (ObjectId.ObjectId -> PC.ProjectedCharacteristics) -> Count.ViewOf -> ObjectId.ObjectId -> Timestamp.Timestamp -> GameState.GameState -> ObjectId.ObjectId -> Set.Set CardType.CardType -> Affected.Affected -> Rewrite.Modification -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applyModification lenderOf viewOf src stamp gs oid unitTypes affected m pc =
  let context = modificationContext viewOf src gs oid
      granting = grantingTo pc
      grantingTo receiver k =
        let granter = Game.lookupObject src gs
            chosen = Maybe.fromMaybe Set.empty (Game.currentChoice Chosen.Colors src gs)
            stampedBy limit attacher = maybe False ((<= limit) . Object.timestamp) (Game.lookupObject attacher gs)
            already = foldMap (\g -> filter (stampedBy (Object.timestamp g)) (Set.toList (Game.attachments oid gs))) granter
            -- CR 702.16a / 613.1f: the colours of the permanents the group
            -- admits, read off the running board in the granter's frame, so
            -- layer 5 has written them (Empty-Shrine Kannushi). CR 607.2a /
            -- 406.1: the card types of the exiled cards the group admits, the
            -- granter's pile among them (Mirror Golem). CR 702.16a / 613.1f:
            -- the receiver's own colours, as layer 5 left them, for "each of
            -- its colors" (Earnest Fellowship). CR 202.3: the mana values of
            -- the permanents the group admits, a permanent's X being 0 (CR
            -- 202.3e; Rebbec, Architect of Ascension).
            admitted group = Seq.filter (\v -> Filter.matches context v group)
            shared trait anchor = case (trait, anchor) of
              (Trait.Color, Anchor.Evaluated) ->
                Just (fmap Filter.Type.HasColor (Set.toList (PC.colors receiver)))
              (Trait.Color, Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate group) ->
                Just (fmap Filter.Type.HasColor (Set.toList (foldMap Filter.colors (admitted group (Filter.battlefieldViews context)))))
              (Trait.ManaValue, Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate group) ->
                Just (fmap (Filter.Type.Measures . Measures.MkMeasures Measure.ManaValue Comparison.Exactly . Operand.Literal) (Set.toList (foldMap (foldMap Set.singleton . Filter.manaValue) (admitted group (Filter.battlefieldViews context)))))
              (Trait.CardType among, Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.ExiledCards SelfInclusion.IncludesCandidate group) ->
                Just (fmap Filter.Type.HasCardType (Set.toList (foldMap (Filter.cardTypesAmong among) (admitted group (Filter.exiledViews context)))))
              _ -> Nothing
            baked = Keyword.grantedBy src chosen (Game.currentChoice Chosen.Colorless src gs) (Game.currentChoice Chosen.Subtype src gs) (Game.currentChoice Chosen.CardType src gs) (NonEmpty.last <$> Game.currentChoice Chosen.Number src gs) (Game.chosenPlayerOf src gs) (View.controllerOf src gs) already shared k
         in -- CR 113.11: no effect or keyword counter adds a keyword the
            -- object can't have, whichever came first. The scenarios under
            -- data/scenarios/archetype-of-courage prove the static grant, the
            -- counter and the resolution. CR 607.5a: a quality baked empty is no
            -- ability, which the granted-ability cr-607-5a scenarios and
            -- earnest-fellowship-grants-a-colorless-creature-no-ability prove.
            if Keyword.qualityAdmitsNothing baked || barred (PC.barredKeywords receiver) baked
              then receiver
              else receiver {PC.keywords = Map.insertWith (+) baked 1 (PC.keywords receiver)}
   in case m of
        -- CR 613.1f layer 6: a grant adds an ability, so two grants of the same
        -- keyword count twice. Keyword.grantedBy bakes the granter into CR
        -- 702.16n's "this Aura", its entry choices into CR 607.2d's "the chosen
        -- color", card type and parity and CR 702.14a's "landwalk of the chosen type", and its
        -- controller and the attachments stamped no later than it into CR
        -- 702.16p's spare; Parun.AuraSpec's White Ward, Cho-Manno's
        -- Blessing and Benevolent Blessing cases and data/scenarios/'s
        -- Traveler's Cloak scenario prove them.
        Modification.GainKeyword k -> granting k
        -- CR 613.1f layer 6 / CR 202.1a: the same grant, with the keyword's
        -- [cost] read off the RECEIVING object rather than written on the granter
        -- -- "the scavenge cost is equal to its mana cost".
        --
        -- Read from `pc` rather than from the face, which is CR 707.2's copiable
        -- mana cost: a card in a graveyard that is a copy of something else is
        -- priced at what it copies, since the fold is seeded from
        -- copiableCharacteristics and the layer-1 snapshot carries the cost. No
        -- layer writes one, so for everything that is copying nothing this is the
        -- printed face's cost. Nothing when there is none (Ancestral Vision),
        -- which is CR 118.6's unpayable cost, exactly what Cost.mana's own Maybe
        -- means -- and honest, since no cost equal to no mana cost can be paid.
        --
        -- An {X} copied out of the mana cost of a card cast for it stays an
        -- {X}, per CR 107.3a: CR 107.3g's zero settles the card's own mana
        -- VALUE where it lies (CR 202.3e), not this alternative cost, which is
        -- paid at CR 601.2h after CR 601.2a has put the spell on the stack.
        -- data/scenarios/cast's cr-107-3a-a-granted-flashback-x-r scenario
        -- proves it, with Lier granting Blaze its own {X}{R}.
        -- Encore's stays too (Araumi of the Dead Tide's 2020-11-10 ruling);
        -- scavenge's is 0, which Keyword.withCost settles.
        --
        -- Baked by `granting` as GainKeyword's is: Scotty, Miracle Worker's
        -- Filter.IsSource names Scotty (Parun.Types.BeamMeUp's unreturnable).
        Modification.GainKeywordAtManaCost keyword ->
          granting (Keyword.withCost keyword (Just pc))
        -- CR 613.1f layer 6 / CR 702.5c: an APPEND, since "if an Aura has
        -- multiple instances of enchant, all of them apply" -- the printed
        -- instances are in the seed and this adds to them, so
        -- Parun.Engine.Card.foldEnchant conjoins the two exactly as it conjoins two
        -- printed ones.
        Modification.GainEnchant slot ->
          pc {PC.enchant = PC.enchant pc <> [slot]}
        -- CR 613.1f layer 6: the instance named, and only it -- CR 702.5c's
        -- other instances stay.
        Modification.LoseEnchant slot ->
          pc {PC.enchant = filter (/= slot) (PC.enchant pc)}
        -- CR 613.1f layer 6 / CR 601.3: an APPEND beside the printed ones.
        Modification.GainCastingPermission permission ->
          pc {PC.castingPermissions = PC.castingPermissions pc <> [permission]}
        -- CR 613.1f layer 6: one whole quoted ability. Appended to the card's own
        -- printed abilities, which is what makes it the RECEIVER's (CR 113.7, CR
        -- 602.2, CR 603.3a, CR 303.4e) and lets two grants stack in CR 613.7
        -- timestamp order. The case is on CR 113.3's ability KIND, which decides
        -- only which list the ability joins -- nothing here reads what the
        -- ability does.
        --
        -- An object-affecting STATIC ability a resolution granted joins only
        -- storedStaticAbilities, which says that the object has it (CR 113.12):
        -- its set is fixed (CR 611.2c), so its effect is gathered before this
        -- fold runs, which is permanentParts' reading of a stored grant through
        -- Parun.Engine.Projection.View.grantedStaticAbilitiesOf. One another
        -- static ability grants is RECORDED, since only this fold knows who it
        -- reaches; withStaticGrants reads the record back to gather its effect.
        -- A RULE ability, which CR 613.11 applies after the layers, takes the
        -- same split: a resolution's grant is read off the stored effect, and a
        -- static ability's is recorded here; grantedRuleAbilities reads both.
        -- A PLAYER ability, applied after the layers too (CR 613.10), is
        -- recorded here whoever grants it.
        --
        -- CR 113.2c: an ability printing a once-only rider is named for its
        -- granter (Binding.acquiredFrom), so a new granter's is a different
        -- ability, unspent, as the rulings on Tyvar the Bellicose say; one
        -- regained from the same granter is the same ability, still spent
        -- (docs/decisions/a-rider-ability-regained-from-one-granter-stays-spent.md).
        -- The Well Rested, Tyvar, Aura Graft and Touch of Vitae files in
        -- data/scenarios prove it. CR 607.1a / 607.5: so is every ability
        -- another object lends, so what it exiles is linked to its own pair and
        -- none of the receiver's (Binding.isLinkedExile); one the receiver
        -- grants itself counts as printed and stays unnamed.
        Modification.GainAbility g -> case g of
          -- The cost names its granter by id (Binding.grantingPermanent);
          -- data/scenarios' Fishing Pole files prove each names its own. The
          -- effect does too (bakeGranter). One that reads its granter by slot
          -- is named for it, so Binding.setGranter can bind the slot as it is
          -- activated or put on the stack (CR 608.2h).
          GrantedAbility.Activated a ->
            pc {PC.activatedAbilities = PC.activatedAbilities pc <> [bakeGranterActivated src (namedForGranter src oid a)]}
          GrantedAbility.Triggered t ->
            let forGranter = t {TriggeredAbility.name = Just (Binding.acquiredFrom src (TriggeredAbility.name t))}
                named = case TriggeredAbility.limit t of
                  TriggerLimit.Unlimited -> if src /= oid || readsGranter (TriggeredAbility.modal t) then forGranter else t
                  TriggerLimit.PerTurn _ -> forGranter
                  TriggerLimit.OncePerGame -> forGranter
             in pc {PC.triggeredAbilities = PC.triggeredAbilities pc <> [named {TriggeredAbility.modal = bakeGranter src (TriggeredAbility.modal named)}]}
          GrantedAbility.Static sa -> case affected of
            Affected.TheseObjects _ -> pc {PC.storedStaticAbilities = PC.storedStaticAbilities pc <> [sa]}
            _ -> pc {PC.grantedStaticAbilities = PC.grantedStaticAbilities pc <> [(stamp, sa)]}
          -- Parun.ObjectRestrictionSpec's Zurgo group proves it.
          GrantedAbility.Rules rules -> case affected of
            Affected.TheseObjects _ -> pc {PC.storedRuleAbilities = PC.storedRuleAbilities pc <> rules}
            _ -> pc {PC.grantedRuleAbilities = PC.grantedRuleAbilities pc <> rules}
          -- CR 614.1 / 113.7: replacementsOf reads this list off the finished
          -- projection, so the row is the receiver's and its IsSource is the
          -- receiver. Parun.CastPermissionSpec's "CR 613.1f The Eighth Doctor's
          -- quoted replacement exiles the permanent it was granted to" proves it.
          GrantedAbility.Replacement r ->
            pc {PC.replacementEffects = PC.replacementEffects pc <> [r]}
          -- CR 613.10: a player ability applies after the layers, so the fold
          -- only records it; Parun.Engine.PlayerEffect reads it off the finished
          -- projection with the receiver as its source (CR 113.7).
          -- Parun.PlayerEffectSpec's NerdRage group proves it.
          GrantedAbility.Player p ->
            pc {PC.grantedPlayerAbilities = PC.grantedPlayerAbilities pc <> [(stamp, costRowForGranter src oid p)]}
          -- CR 601.2f: recorded for Parun.Engine.Cost.selfReductions, which reads
          -- it off the projection of the card being cast.
          GrantedAbility.SelfCostReduction r ->
            pc {PC.grantedCostReductions = PC.grantedCostReductions pc <> [r]}
          -- CR 118.9: recorded for Parun.Engine.Cost.costsFor, which reads it
          -- off the projection of the card being cast.
          GrantedAbility.SelfAlternativeCost a ->
            pc {PC.grantedAlternativeCosts = PC.grantedAlternativeCosts pc <> [a]}
          -- CR 609.4b: recorded for Parun.Engine.PlayerEffect.spendManaAsThoughFor,
          -- which reads it off the projection of the card being cast.
          GrantedAbility.SelfSpendManaAsThough clause ->
            pc {PC.grantedSpendManaAsThough = PC.grantedSpendManaAsThough pc <> [clause]}
        -- CR 702.165a's grant never reaches a STORED effect: Resolve.Common's
        -- expandGrant turns it into the ordinary GainKeyword and GainAbility
        -- arms above as the ability resolves, so nothing with this
        -- modification is ever put in StoredEffects.continuousEffects. The
        -- identity keeps the walk total, which is the posture SetController's
        -- arm below takes.
        Modification.GainAbilitiesOfSource _ -> pc
        -- CR 702.1c / 613.1f: a STATIC ability's grant, one GainKeyword per
        -- distinct keyword the designator names among the objects in the zone
        -- its Filter matches, framed by `src` and read each time the fold
        -- runs, so it ends when the card that had the keyword leaves. A
        -- resolving ability's is expanded first (Resolve.Common's expandGrant)
        -- and never reaches here.
        --
        -- Read through `viewOf`, so an ability another layer-6 effect took
        -- from the card is not found (CR 613.8a; modificationReads). The
        -- scenarios cairn-wanderer-has-every-landwalk-and-protection-in-a-graveyard
        -- and cairn-wanderer-finds-nothing-yixlid-jailer-took prove the two.
        --
        -- CR 608.2i: a card that has left exile answers as it last existed
        -- there. The soulflayer-* scenarios prove it.
        Modification.GainKeywordsAmong designator from among ->
          let holderView = Count.orLastKnown viewOf gs
              holders = filter (maybe False (\view -> Filter.matches context view among) . holderView) (keywordHolders from src gs)
              found = foldMap (foldMap (Map.keysSet . Filter.keywords) . holderView) holders
           in Foldable.foldl' grantingTo pc (filter (Keyword.designates designator) (Set.toAscList found))
        -- CR 613.1f / 607.2a: the activated abilities of each card the payload
        -- walks that its Filter matches, framed by `src`, as it has them (`lenderOf`),
        -- each with the payload's restrictions added. Like
        -- GainAbility above, the receiver is their source (CR 113.7). The
        -- Filter's IsExiledWithSource reads as no ability of `src`'s
        -- (Filter.reader is Nothing), so the craft pile is the cards linked
        -- under Binding.craftLink (CR 702.167c), nothing `src`'s other abilities
        -- exile, and OwnAbilities is every card linked to `src` but those an
        -- ability it acquired this way exiled and its OfCreator pile
        -- (Binding.isLinkedExile): CR 607.2a
        -- links this ability only to exiling abilities printed beside it, and CR
        -- 607.5 an acquired one only to its own pair.
        --
        -- CR 602.5c / 607.5: each is named for the card it came from and its
        -- own name (Binding.acquiredFrom), so two identically worded
        -- abilities from two cards are two to a restriction on their use, and
        -- a named one is not the holder's own ability of that name. A name
        -- stated inside it means its twin from the same card
        -- (Binding.nameAsRead).
        --
        -- Parun.ActivateSpec's Locus of Enlightenment case proves all three, and
        -- its Gliding Licid case the named twins. The Steward of the Harvest
        -- scenarios prove the other pile, and the Patchwork Crawler pair what
        -- an acquired ability exiled. A Filter naming no pile is proved by
        -- data/scenarios/mairsil-the-pretender-activates-each-caged-ability-once-each-turn.json,
        -- and two cards' identically worded abilities by
        -- data/scenarios/mairsil-the-pretender-a-twin-ability-from-another-card-is-not-spent.json.
        --
        -- CR 401.5: atop a library, only a card that is shown: a new top card
        -- lends nothing until the spell becomes cast or the ability activated
        -- (Game.shownTop, the ruling on Conspicuous Snoop). A card returned to
        -- the top from within its library is a new object (CR 401.6,
        -- Event.settleShown), so it lends afresh.
        --
        -- CR 404 / 108.2: in a graveyard, only a card, never a token awaiting
        -- CR 704.5d (Game.cardsIn).
        --
        -- CR 403.3 / 613.8a: on the battlefield, each other permanent, lending
        -- the abilities it has as layer 6 stands rather than its copiable
        -- values, so the lend waits for an effect changing them (changesGrant).
        -- The manascape-refractor-* scenarios prove it.
        --
        -- CR 305.6: a land with a basic land type lends its intrinsic mana
        -- ability, in any zone; the scenario
        -- mairsil-the-pretender-has-a-caged-dryad-arbor-s-intrinsic-mana-ability
        -- proves one in exile.
        --
        -- CR 605.1a: where the payload names one kind of activated ability,
        -- only that kind (Sharkey, Tyrant of the Shire's "except mana
        -- abilities"), which
        -- sharkey-tyrant-of-the-shire-has-opponents-land-abilities-except-mana-abilities
        -- proves.
        --
        -- CR 702.1: a keyword's activated ability is one of them (the ruling on
        -- Koh, the Face Stealer), proved by the scenario
        -- koh-the-face-stealer-has-an-activated-keyword-of-the-chosen-card.
        --
        -- CR 603.1 / 702.1: where the payload says so, its triggered abilities
        -- too, a keyword's among them (the same ruling),
        -- named as the activated ones are, so what one of them exiles is
        -- linked to no ability printed on `src` (CR 607.5). The scenarios
        -- koh-the-face-stealer-has-the-triggered-ability-of-the-last-chosen-card
        -- and koh-the-face-stealer-has-a-triggered-keyword-of-the-chosen-card
        -- prove the two.
        --
        -- CR 702.1d: a keyword lending either is RECORDED (PC.lentKeywords),
        -- so the object is one with that keyword (Keyword.heldBy) and its
        -- abilities are minted from the record, named and restricted as the
        -- printed ones are. Never added to PC.keywords: the keyword's static
        -- and replacement abilities are not lent, and a wholly static keyword
        -- is not recorded (Keyword.lends), which
        -- koh-the-face-stealer-has-no-static-keyword-of-the-chosen-card proves.
        --
        -- LoseKeyword, LoseKeywordFamily and CantHaveKeyword below take a
        -- recorded keyword, which the scenario
        -- barbed-foliage-takes-the-flanking-koh-the-face-stealer-borrowed
        -- proves of the first, and CR 113.11's bar here keeps one out. Unproven
        -- of the bar and the other two.
        --
        -- CR 602.1b: with them the "this ability costs {1} less to activate"
        -- of each, part of the ability and kept as a player ability beside it
        -- (lentCostRows). The scenarios
        -- manascape-refractor-draws-with-an-opponent-s-mariposa-military-base-for-your-rad-counters
        -- and trazyn-the-infinite-equips-with-plate-armor-for-less prove it.
        --
        -- CR 603.7: with them the delayed abilities those abilities arm by
        -- name, filed under the lending card's name and titled as the
        -- triggered ones are, so an acquired ability reads its own card's
        -- (Binding.delayedAsRead) and one that arms a second reads it too. The
        -- scenarios koh-the-face-stealer-arms-the-delayed-trigger-of-the-chosen-card
        -- and myr-welder-arms-the-delayed-trigger-of-an-acquired-ability
        -- prove the triggered and the activated reader, and
        -- koh-the-face-stealer-s-borrowed-delayed-trigger-arms-a-second the
        -- title.
        Modification.GainCardAbilities (CardAbilities.MkCardAbilities from criterion triggered only loyalty extra) ->
          let (zone, walked) = lendersFrom from src gs
              -- Not the receiver, which has its own abilities already.
              lenders = case from of
                LentCards.OnTheBattlefield -> filter (/= oid) walked
                _ -> walked
              cards = filter (maybe False (\view -> Filter.matches context view criterion) . viewOf) lenders
              -- CR 613.8a: a lender lends the abilities it has as this layer
              -- stands, off `resolve`'s running board (modificationReads sends
              -- this layer there). Off the battlefield the board holds each one
              -- a layer-6 effect can reach, and any other has its own text. The
              -- scenarios projection/cr-613-8b-necrotic-ooze-finds-nothing-* and
              -- patriars-humiliation/cr-613-1f-agatha-s-soul-cauldron-* prove it.
              named card a = a {ActivatedAbility.name = Just (Binding.acquiredFrom card (ActivatedAbility.name a))}
              -- CR 113.6 / 702.178b: a card has, where it is, only the "as long
              -- as" grants that function there (AbilityZone.grantFunctionsIn).
              lent card = let copied = lenderOf card in filter (lendsKind only loyalty) (intrinsicManaAbilitiesOf copied <> filter (AbilityZone.grantFunctionsIn Zone.Battlefield (PC.delayedAbilities copied) zone) (PC.activatedAbilities copied))
              gained = foldMap (\card -> fmap (named card) (lent card)) cards
              restricted a = a {ActivatedAbility.restrictions = ActivatedAbility.restrictions a <> extra}
              keywords card = filter (not . barred (PC.barredKeywords pc) . LentKeyword.keyword) (lentKeywordsOf triggered extra card (lenderOf card))
              fired = if triggered then foldMap (\card -> fst (lentTriggersOf card (lenderOf card))) cards else []
              armable card = snd (lentTriggersOf card (lenderOf card))
              costRows = foldMap (\card -> fmap ((,) stamp) (lentCostRows card (fmap (named card) (lent card)) (keywords card) (lenderOf card))) cards
           in pc {PC.activatedAbilities = PC.activatedAbilities pc <> fmap restricted gained, PC.triggeredAbilities = PC.triggeredAbilities pc <> fired, PC.delayedAbilities = Map.union (PC.delayedAbilities pc) (foldMap armable cards), PC.lentKeywords = PC.lentKeywords pc <> foldMap keywords cards, PC.grantedPlayerAbilities = PC.grantedPlayerAbilities pc <> costRows}
        -- CR 702.1d: a keyword a resolving lend took (Resolve.Common's
        -- expandGrant), recorded as the arm above records one, and kept out
        -- by CR 113.11's bar likewise. The scenario
        -- quicksilver-elemental-with-gained-level-up-is-a-creature-with-level-up
        -- proves it.
        Modification.GainLentKeyword lent
          | barred (PC.barredKeywords pc) (LentKeyword.keyword lent) -> pc
          | otherwise -> pc {PC.lentKeywords = PC.lentKeywords pc <> [lent]}
        -- CR 613.1f / 123.7a: the abilities printed on the ability stickers on
        -- each object `stickered` matches, read off the stickers and never off
        -- that object's projection, so a layer-6 loss there does not reach
        -- them. Each goes through the GainKeyword or GainAbility arm, the
        -- receiver its source (CR 113.7). The scenarios
        -- data/scenarios/sticker/cr-123-7a-shadowspear-* and
        -- cr-123-7a-clandestine-chameleon-* prove it, for Pin Collection and
        -- Clandestine Chameleon.
        Modification.GainAbilitiesOfStickers stickered ->
          let holding sid obj rest =
                if not (Seq.null (Object.stickers obj)) && maybe False (\view -> Filter.matches context view stickered) (viewOf sid)
                  then Foldable.toList (Object.stickers obj) <> rest
                  else rest
              granted = do
                p <- Map.foldrWithKey holding [] (GameState.objects gs)
                Just (StickerContent.Ability sticker) <- [Game.stickerContent (StickerPlacement.sticker p) gs]
                stickerGrants sticker
           in Foldable.foldl' (flip (applyModification lenderOf viewOf src stamp gs oid unitTypes affected)) pc granted
        -- CR 604.3: a CDA is a static ability, so this loses it too.
        --
        -- `kind` narrows the removal to one side of CR 605.1 (Blood Sun). An
        -- activated or triggered ability is judged by ManaAbility's CR 605.1a
        -- and 605.1b; every other list here holds no mana ability, so it goes
        -- with the non-mana ones. The scenarios blood-sun/* prove it.
        Modification.LoseAllAbilities kind ->
          let loses = losesKind kind
              nonMana = loses AbilityKind.NonManaAbility
              wiped :: (Monoid a) => a -> a
              wiped xs = if nonMana then mempty else xs
           in pc
                { PC.keywords = wiped (PC.keywords pc),
                  PC.rewordedKeywords = wiped (PC.rewordedKeywords pc),
                  -- data/scenarios/agatha-s-soul-cauldron-s-lent-keyword-ability-is-lost-with-all-abilities.json
                  -- proves it.
                  PC.lentKeywords = wiped (PC.lentKeywords pc),
                  PC.characteristicPT = if nonMana then Nothing else PC.characteristicPT pc,
                  PC.characteristicColors = if nonMana then Nothing else PC.characteristicColors pc,
                  PC.countsAsNamedFor = wiped (PC.countsAsNamedFor pc),
                  PC.activatedAbilities = filter (not . loses . ManaAbility.activatedKind) (PC.activatedAbilities pc),
                  PC.replacementEffects = wiped (PC.replacementEffects pc),
                  PC.triggeredAbilities = filter (not . loses . ManaAbility.triggeredKind) (PC.triggeredAbilities pc),
                  -- A GRANTED player ability goes in CR 613.7 order, which only the
                  -- fold knows; the copiable ones are gated outside it
                  -- (abilityRemoval).
                  PC.grantedPlayerAbilities = wiped (PC.grantedPlayerAbilities pc),
                  -- The same for a granted cost reduction. Unproven: no test wipes
                  -- a card carrying a granted one.
                  PC.grantedCostReductions = wiped (PC.grantedCostReductions pc),
                  -- The same for a granted alternative cost. Unproven: no test
                  -- wipes a card carrying a granted one.
                  PC.grantedAlternativeCosts = wiped (PC.grantedAlternativeCosts pc),
                  -- The same for a granted mana-spending permission. Unproven: no
                  -- test wipes a card carrying a granted one.
                  PC.grantedSpendManaAsThough = wiped (PC.grantedSpendManaAsThough pc),
                  -- The same for a granted static ability: only an EARLIER grant is
                  -- gone;
                  -- cr-613-7-an-artifact-land-loses-the-static-ability-dan-lewis-gave-it
                  -- in data/scenarios/blood-sun proves it.
                  PC.grantedStaticAbilities = wiped (PC.grantedStaticAbilities pc),
                  -- The same for a granted rule ability;
                  -- urban-burgeoning-s-land-stays-tapped-once-alpine-moon-names-it
                  -- in data/scenarios proves it.
                  PC.grantedRuleAbilities = wiped (PC.grantedRuleAbilities pc),
                  -- The same for what a stored grant or a sticker gave;
                  -- garruk-s-ultimate-costs-a-creature-ruxa-s-bonus and
                  -- whipgrass-entangler-s-target-loses-muraganda-petroglyphs-bonus
                  -- in data/scenarios prove the two.
                  PC.storedStaticAbilities = wiped (PC.storedStaticAbilities pc),
                  PC.storedRuleAbilities = wiped (PC.storedRuleAbilities pc),
                  -- CR 305.6's intrinsic mana ability has no list here to empty, so
                  -- the removal is recorded instead and read back by
                  -- Parun.Engine.Subtype.intrinsicManaOf.
                  PC.lostAbilities = Set.union (Set.filter loses (Set.fromList [minBound .. maxBound])) (PC.lostAbilities pc),
                  -- CR 113.6g: a spell's own "can't be countered" and "can't be
                  -- copied" go too; the scenarios patriars-humiliation/cr-113-6g-*
                  -- prove the first.
                  PC.counterability = if nonMana then Counterability.Counterable else PC.counterability pc,
                  PC.copyability = if nonMana then Copyability.Copyable else PC.copyability pc,
                  -- CR 702.5a makes enchant an ability, so CR 613.1f's removal takes
                  -- it with the rest. The scenario
                  -- aura/cr-704-5m-an-aura-that-loses-its-enchant-ability-is-buried
                  -- proves it.
                  PC.enchant = wiped (PC.enchant pc),
                  -- CR 601.3's permission is an ability too; the scenario
                  -- kethis-the-hidden-hand-permission-is-lost-to-a-later-yixlid-jailer
                  -- proves it.
                  PC.castingPermissions = wiped (PC.castingPermissions pc)
                }
        -- CR 613.1f layer 6, the wipe above narrowed to one name: every ability
        -- the card gave this name goes, and every other ability stays. A Licid
        -- keeps "Enchanted creature has flying" while losing the ability that
        -- animated it, which is the whole difference between the two arms.
        --
        -- Reaches the lists whose members carry a name: the activated
        -- abilities (Gliding Licid), the triggered abilities (Synthetic Silenced
        -- Sentinel) and the printed replacements (Glittering Lion, whose "{3}:"
        -- removes a PREVENTION ability -- CR 614.1 / 615.1 make that a static
        -- ability's continuous effect). Nothing else is emptied -- not the
        -- keywords, not the CDA -- because the clause names one ability.
        --
        -- A printed static ability's effect is not in this record: it is
        -- dropped where it is gathered (abilitiesRemovedBy, by name), which
        -- Parun.ActivateSpec's Synthetic Muted Captain group proves. A GRANTED
        -- static, player or rule ability goes here in CR 613.7 order, as
        -- LoseAllAbilities' arm takes it. Parun.ActivateSpec's Synthetic
        -- Tethering Charm group proves the rule ability; the static and player
        -- ones are unproven, since no card in data/cards/ grants a named one.
        Modification.LoseNamedAbility n -> Count.keepNamedAbilities (/= Just n) pc
        -- CR 613.1f layer 6: the mirror of GainKeyword above. A DELETE and not a
        -- decrement: the clause takes the ABILITY away, and the CR has no
        -- removal that spends one instance of one, so every grant standing at
        -- this point in the timestamp order goes together. A later grant puts it
        -- back, which is CR 613.7 and not this arm. Keyword.leftAfterLosing adds
        -- CR 702.22b's "bands with other" abilities to banding, and reads
        -- protection by its quality (CR 702.16h).
        Modification.LoseKeyword k -> View.keepingKeywords (Keyword.leftAfterLosing k) pc
        -- CR 613.1f layer 6, scoped to CR 702.14a's generic term rather than to
        -- one written instance: every key whose family matches goes, so
        -- Hammerheim takes forestwalk and swampwalk off a Stalker Hag together.
        -- A DELETE per key for the arm above's reason -- the clause takes the
        -- ability away, not one instance of it.
        --
        -- Keyword.familyOf answers Nothing for a nullary keyword but trample, which
        -- the Just here keeps out: flying has no family, so no family removal reaches it.
        Modification.LoseKeywordFamily f ->
          View.keepingKeywords (unlessTaken ((== Just f) . Keyword.familyOf)) pc
        -- CR 113.11: the object loses the keyword, as the two arms above take
        -- it, and `granting` adds it no more for as long as this applies.
        Modification.CantHaveKeyword d ->
          (View.keepingKeywords (unlessTaken (Keyword.designates d)) pc) {PC.barredKeywords = Set.insert d (PC.barredKeywords pc)}
        -- An absent half is not set at all (CR 613.4b's "and/or").
        Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) ->
          pc
            { PC.power = maybe (PC.power pc) (setPT (PC.power pc) . Quantity.evaluate viewOf context gs oid) p,
              PC.toughness = maybe (PC.toughness pc) (setPT (PC.toughness pc) . Quantity.evaluate viewOf context gs oid) t
            }
        Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) ->
          pc
            { PC.power = addPT (PC.power pc) (Quantity.evaluate viewOf context gs oid p),
              PC.toughness = addPT (PC.toughness pc) (Quantity.evaluate viewOf context gs oid t)
            }
        -- CR 205.1a/205.1b: the Replace mode replaces only the creature types
        -- (CR 205.3m), strips no abilities and touches no card type; InAddition
        -- keeps every creature type already present. The Replace runs whether or
        -- not CR 205.3d then lets the new type in, which no board can tell
        -- apart: a creature type is only ever present on an object one of whose
        -- card types correlates with it, so an object this arm refuses has none
        -- to replace.
        Modification.CreatureSubtype mode s ->
          gainSubtype unitTypes s $ case mode of
            ChangeMode.Replace -> pc {PC.subtypes = Set.filter (not . Subtype.isCreatureType) (PC.subtypes pc)}
            ChangeMode.InAddition -> pc
        -- The same add over a family's whole list. For the creature types (CR
        -- 702.73a) applySubtypeDefining writes the same thing at the start of
        -- this layer (CR 613.3); this runs in timestamp order (CR 613.7).
        Modification.AddEverySubtype family ->
          pc {PC.subtypes = Set.union (gainableSubtypes unitTypes (Subtype.everyInFamily family)) (PC.subtypes pc)}
        -- CR 205.1a's last sentence: the removal reaches the card type's subtype
        -- set (Subtype.correlatedCardTypes) and nothing else, so PC.cardTypes and
        -- PC.supertypes are untouched here: a stripped artifact creature is still
        -- an artifact and still a creature, a stripped legendary land still
        -- legendary.
        Modification.LoseEverySubtype cardType ->
          pc {PC.subtypes = Set.filter (not . Set.member cardType . Subtype.correlatedCardTypes) (PC.subtypes pc)}
        -- CR 205.1a's set again, over the creature types the linked card has
        -- (Quantity.lastCardExiledWith's pick), read off its projected view. With
        -- no such card the arm is the identity, the "as long as" Duplicant's
        -- static ability states as its condition.
        Modification.SetCreatureSubtypesOfLastCardExiledWith criterion ->
          case Quantity.lastCardExiledWith viewOf context gs criterion >>= viewOf of
            Nothing -> pc
            Just view ->
              pc
                { PC.subtypes =
                    Set.union
                      (gainableSubtypes unitTypes (Set.filter Subtype.isCreatureType (Filter.subtypes view)))
                      (Set.filter (not . Subtype.isCreatureType) (PC.subtypes pc))
                }
        -- CR 205.1b's add again, over CR 205.3g's, CR 205.3h's and CR 205.3j's
        -- families: the object keeps every subtype it had. Literally the two
        -- adds above, and deliberately so -- what differs is CR 612.2's gate,
        -- which lives on the constructor rather than here. CR 205.1a's Replace
        -- drops the subtypes of the new one's own set first, CreatureSubtype's
        -- posture toward an object CR 205.3d then refuses. Proved by
        -- data/scenarios/board-effect's Synthetic Spark Mantle scenario.
        Modification.Subtype mode s ->
          gainSubtype unitTypes s $ case mode of
            ChangeMode.Replace -> pc {PC.subtypes = Set.filter (Set.disjoint (Subtype.correlatedCardTypes s) . Subtype.correlatedCardTypes) (PC.subtypes pc)}
            ChangeMode.InAddition -> pc
        -- CR 205.1a's last sentence: the removal touches no card type, and CR
        -- 205.3d gates only a gain, so the delete is unconditional. Proved by
        -- the haunted-plate-mail scenarios' Subtypes checks and Magnetic Theft's
        -- refused target.
        Modification.RemoveSubtype s -> pc {PC.subtypes = Set.delete s (PC.subtypes pc)}
        -- CR 205.1b's add keeps every subtype. CR 205.1a's set, and the whole of
        -- it: the new card type replaces the existing ones; instant and sorcery
        -- survive; and a subtype whose family correlates with no card type the
        -- object now has goes with the type that carried it. A subtype
        -- Parun.Engine.Subtype cannot classify answers with the empty set and is
        -- kept. No ability clause: CR 205.1a says nothing about abilities.
        Modification.CardType mode _ -> case mode of
          ChangeMode.InAddition ->
            pc {PC.cardTypes = cardTypesAfter m (PC.cardTypes pc)}
          ChangeMode.Replace ->
            pc
              { PC.cardTypes = cardTypesAfter m (PC.cardTypes pc),
                PC.subtypes = Set.filter (View.correspondsTo unitTypes) (PC.subtypes pc)
              }
        -- CR 205.1a's removal, which carries the SAME subtype consequence as the
        -- set above and so is written the same way: the type goes, and a subtype
        -- left correlating with no card type the object still has goes with it.
        Modification.LoseCardType _ ->
          pc
            { PC.cardTypes = cardTypesAfter m (PC.cardTypes pc),
              PC.subtypes = Set.filter (View.correspondsTo unitTypes) (PC.subtypes pc)
            }
        -- CR 205.4b: a gain inserts into the supertype set. CR 205.4 gives an
        -- object a SET of supertypes, so a second grant does not stack.
        Modification.AddSupertype t ->
          pc {PC.supertypes = Set.insert t (PC.supertypes pc)}
        -- CR 205.4b's other direction, a delete; removing one the object never had
        -- is the identity rather than an error.
        Modification.RemoveSupertype t ->
          pc {PC.supertypes = Set.delete t (PC.supertypes pc)}
        -- CR 305.7's set, with the type written into card data, and its last
        -- sentence's add, which keeps the land's types and rules text.
        Modification.LandSubtype mode s -> case mode of
          ChangeMode.Replace -> setLandSubtypeTo unitTypes s pc
          ChangeMode.InAddition -> gainSubtype unitTypes s pc
        -- The two arms above, with the type read off the source's own entry
        -- choice (CR 614.1c). A source with no choice sets and strips nothing
        -- (CR 607.5a): the scenario
        -- cr-607-5a-a-convincing-mirage-copy-with-no-chosen-type-leaves-urborg-its-ability
        -- proves it. A resolution stores this arm already baked
        -- (freezeQuantities).
        Modification.ChosenSubtype ordinal mode family ->
          case ChosenSubtype.subtype <$> (ChoiceOrdinal.chosenAt ordinal =<< Game.currentChoice Chosen.Subtype src gs) of
            Nothing -> pc
            Just s -> applyModification lenderOf viewOf src stamp gs oid unitTypes affected (chosenSubtypeAs mode family s) pc
        -- CR 612.1/612.2: a text-changing effect swaps a subtype word in the type
        -- line, the rules text, the keywords (CR 702.14a) and the CDA (CR 208.2a /
        -- 604.3), and a colour word in the rules text and keywords. Layer 3, so
        -- it folds before layer 4, and it reaches nothing a later layer GRANTS
        -- (CR 613.1c/613.1d, CR 612.3). A colour word never touches PC.colors:
        -- an object's colour is its mana cost's and colour indicator's (CR
        -- 105.2), neither of which is a word. Parun.ProjectionSpec's Sleight of
        -- Mind group proves it.
        --
        -- Map.mapKeysWith (+) rather than Map.mapKeys: the swap can collide two
        -- keys, as with islandwalk and swampwalk hacked Island -> Swamp. The pair
        -- is recorded in PC.wordChanges, in CR 613.7 order, so CR 612.5's
        -- exchange can carry it with the text (textChangesAffecting). Rule 702's
        -- minted abilities take no swap of their own: the keyword's written
        -- payload is the only word in them a text change reaches, and it is
        -- rewritten here.
        --
        -- The REWRITTEN counts also go to PC.textChangedKeywords, the keywords
        -- as layer 3 leaves them, before layer 6 grants any. Taken here rather
        -- than later so it lands after the key remap above. Later text changes
        -- overwrite it, which is right: layer 3 finishes before layer 6 begins.
        --
        -- rewriteWithCounters below guards the same hazard on an ENTRY ROW's
        -- counter kinds, where the values are Quantities and the combiner is
        -- Arithmetic.Plus rather than (+).
        --
        -- The static, player and rule-ability lists, gathered off the copiable
        -- values rather than read off the fold (exchangeTextBoxFrom), are
        -- rewritten too, and nothing reads them here but CR 613.8a's
        -- changesText: a word printed only in one of them is still a word this
        -- effect changes. The gather rewrites its own copy with
        -- textChangesAffecting. Parun.ProjectionSpec's "CR 613.8b Kird Ape's
        -- Hack and the exchange loop back to timestamp order" and its Armored
        -- Galleon sibling prove the first and the last; the player list is a
        -- regression fence, no card in data/cards/ pairing a player ability's
        -- word with a second text box that prints it.
        Modification.ChangeWord swap -> applyWordSwaps [swap] pc
        -- CR 612.1 / 612.2, the colour word read off the source's choice
        -- (wordSwapsOf). An unchosen source changes nothing.
        Modification.ChosenColorWord -> applyWordSwaps (wordSwapsOf src gs m) pc
        -- CR 612.5: this object's text box becomes the one the exchange took for
        -- it as it began (exchangedTextBoxes), so nothing that later changes the
        -- other object's reaches it.
        --
        -- CR 707.2 needs nothing here: the copiable values are untouched, so a
        -- Clone of either creature copies the PRINTED text. The scenario
        -- data/scenarios/projection/cr-707-2-a-clone-of-an-exchanged-creature-copies-the-printed-text.json
        -- proves that board.
        Modification.ExchangeTextBoxes -> case Map.lookup oid =<< boxesStampedAt stamp gs of
          Nothing -> pc
          Just box ->
            let from = Foldable.foldl' (\p swap -> applyWordSwaps [swap] p) (TextBox.text box) (TextBox.wordChanges box)
             in exchangeTextBoxFrom from pc
        -- CR 612.6: the top card of the named graveyard's full text replaces
        -- this object's, and the extra text the card writes beside it lands in
        -- the same step, so it is text (CR 612.3) rather than a layer-6 grant.
        -- The card's copiable values are what is read (CR 707.2), so a later
        -- layer-3 effect on this object applies over the substituted text.
        -- The gate on WHICH card is on top -- "as long as ... is a creature card"
        -- -- is the static ability's condition, not this arm's; a graveyard that
        -- is empty or names no one player leaves the object as it was.
        Modification.HasFullText ft -> case Count.playersFor viewOf context gs (FullText.graveyard ft) of
          Just [pid]
            | Just top <- Game.topOfGraveyard pid gs ->
                let withText p g = applyModification lenderOf viewOf src stamp gs oid unitTypes affected (Modification.GainAbility g) p
                 in Foldable.foldl' withText (fullTextFrom (View.copiableCharacteristics top gs) pc) (FullText.alsoHas ft)
          _ -> pc
        -- CR 612.7: every name in the Oracle card reference whose card face
        -- matches, in addition to the object's own. Each name is judged off the
        -- printed characteristics Card.referenceViews pairs it with, so a
        -- token's name and a noncreature card that has become a creature stay
        -- out.
        --
        -- The reference is the faces the game holds (Game.referenceFaces) and
        -- the names the interpreter answered the filter with
        -- (Bookkeeping.referenceNames, which Parun.Engine.Engine's
        -- learnReferenceNames asks for). The first is all a game whose
        -- interpreter holds no reference knows; the second is every other face.
        Modification.AddNamesMatching f ->
          let matching = Map.keysSet (Map.filter (\face -> Filter.matches context (View.viewOfCard face) f) (Game.referenceFaces gs))
              referenced = Map.findWithDefault Set.empty f (Bookkeeping.referenceNames (GameState.bookkeeping gs))
           in pc {PC.names = Set.unions [matching, referenced, PC.names pc]}
        -- CR 612.8: the object loses its names and has only this one. A name
        -- chosen for the source is read off it as ChosenSubtype's type is, an
        -- unchosen source setting nothing.
        Modification.SetName naming -> case naming of
          NameSource.Printed named -> pc {PC.names = Set.singleton named}
          NameSource.Chosen -> case fmap (Set.unions . Map.elems) (Game.currentChoice Chosen.Names src gs) of
            Just named | not (Set.null named) -> pc {PC.names = named}
            _ -> pc
        -- CR 123.6b-c / 612.9: the sticker's word after the first @k@ words of
        -- each name the fold has reached
        -- (docs/decisions/where-a-name-stickers-word-goes-in-an-object-with-several-names.md),
        -- or the name of an object with none.
        Modification.InsertNameWords (NameInsertion.MkNameInsertion ws k) ->
          pc {PC.names = if Set.null (PC.names pc) then Set.singleton (CardName.MkCardName ws) else Set.map (NameWords.insertAfter k ws) (PC.names pc)}
        -- CR 613.1b layer 2: controllerOf reads StoredEffects.continuousEffects
        -- directly. Identity here to keep gather/project's walk total.
        Modification.SetController _ -> pc
        Modification.SetControllerToSource _ -> pc
        -- CR 105.3: the new colours replace all previous ones, or join them
        -- under the parenthetical.
        Modification.Colors ColorScope.AsCharacteristic mode cs -> pc {PC.colors = withColors mode cs (PC.colors pc)}
        -- Ghostly Flame: only the colours its damage is read with, from the
        -- colours the object has. Its affected set reads colours, so CR 613.8a
        -- applies every colour change first, whatever its timestamp: the final
        -- colours are what the card's ruling reads. Proved by
        -- data/scenarios/ghostly-flame-reads-a-colour-a-later-effect-gives-a-creature.json.
        Modification.Colors ColorScope.AsDamageSource mode cs -> pc {PC.damageColors = Just (withColors mode cs (Maybe.fromMaybe (PC.colors pc) (PC.damageColors pc)))}
        -- CR 105.3, the colour read off the source's choice. An unchosen source
        -- changes nothing rather than making the object colourless.
        Modification.ChosenColor mode -> case Game.currentChoice Chosen.Colors src gs of
          Nothing -> pc
          Just cs -> pc {PC.colors = withColors mode cs (PC.colors pc)}
        -- CR 613.4d.
        Modification.SwitchPowerToughness ->
          pc {PC.power = PC.toughness pc, PC.toughness = PC.power pc}
        -- CR 510.1a: a marker read only while assigning combat damage; the
        -- greater amount holds whatever the timestamps
        -- (docs/decisions/whether-assigning-no-combat-damage-beats-assigning-toughness.md).
        Modification.AssignCombatDamage amount ->
          pc {PC.combatDamageAmount = max (PC.combatDamageAmount pc) (Just amount)}
        -- CR 510.1b-c: a marker read only while assigning combat damage; a
        -- second grant of the same option adds nothing, except that a forced
        -- one leaves no "may" to decline.
        Modification.AssignCombatDamageAs obligation o ->
          pc {PC.combatDamageOptions = Map.insertWith min o obligation (PC.combatDamageOptions pc)}
        -- CR 702.184c / 702.179d: a SET, not an accumulation -- each grant is a
        -- bare marker with no count and no source to prefer among several.
        Modification.GrantsController grant ->
          pc {PC.controllerGrants = Set.insert grant (PC.controllerGrants pc)}
        -- CR 613.11: an ACCUMULATION, unlike the marker above -- each grant is
        -- its own "as though"
        -- (docs/decisions/whether-two-crew-power-offsets-add.md, proved by the
        -- scenario
        -- `hotshot-mechanic-under-stoic-star-captain-crews-a-crew-6-vehicle-alone-adding-both-offsets`),
        -- appended so Parun.Engine.Keyword.tapsCounted reads them in the
        -- timestamp order CR 613.11 applies them in.
        Modification.TapsCounting keywords count ->
          pc {PC.tapCounts = Map.unionWith (<>) (PC.tapCounts pc) (fmap (\permanent -> [(permanent, count)]) keywords)}
        -- Alchemy's "intensifies by N": an object with no starting intensity
        -- counts from 0.
        Modification.Intensify n ->
          pc {PC.intensity = fmap (Maybe.fromMaybe 0 (PC.intensity pc) +) (Quantity.evaluate viewOf context gs oid n)}
        -- GrantsController's posture: a bare marker, so a second grant adds
        -- nothing.
        Modification.LoyaltyIsToughness ->
          pc {PC.loyaltyIsToughness = True}
        -- CR 607.2e: a bare marker, read as a card is put into exile.
        Modification.NotesExiled ->
          pc {PC.notesExiled = True}
        -- CR 120.6 / 704.5g: a marker, read wherever lethal damage is.
        Modification.LethalDamage reading ->
          pc {PC.lethalDamage = Set.insert reading (PC.lethalDamage pc)}
        -- CR 701.15b: goaded by the seat freezeQuantities baked at resolution,
        -- or, for a static ability (Koloth, Tribble Hunter), by the source's
        -- controller, derived here as SetControllerToSource derives its
        -- player. CR 701.15d's second goad by the same player is Set.insert
        -- doing nothing.
        Modification.Goaded goader ->
          pc {PC.goadedBy = Foldable.foldr Set.insert (PC.goadedBy pc) (Foldable.asum [goader, View.controllerOf src gs])}

-- CR 201.5a: the granter's id (Binding.grantingPermanent) baked into the
-- effects of an ability it grants, as Filter.bakeCost bakes it into the cost:
-- every Filter an effect holds outright, through an ObjectRef or through a
-- Quantity, however deep the effect is nested, and every Filter a clause's
-- condition counts over. Named by id, so a granter that has since changed
-- zones is a different object and is not found (CR 400.7).
-- data/scenarios' Trusty Boomerang files prove the object and its Heliod's
-- Punishment files the condition. The triggered arm shares the bake,
-- unproven there: Animal Friend's "other than Animal Friend" reaches it, but
-- dropping it leaves that card's scenarios green. A slot-named position is
-- readsGranter's, and Spare Dagger's payment, no effect, is not descended into.
--
-- Unprinted: the name in a target slot's filter, judged before
-- Binding.setGranter binds the slot, or in a quoted ability, where this does
-- not descend; a delayed ability it arms captures the slot (CR 603.7c).
-- Parun.AbilitySlotLintSpec's "no granted ability names its granter in a target
-- filter or a quoted ability" keeps both out of card data.
bakeGranter :: ObjectId.ObjectId -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
bakeGranter granter =
  let effect = Identity.runIdentity . Children.effectChildren Children.effectLeaves {Children.onEffect = Identity.Identity . effect, Children.onObjectRef = Identity.Identity . ref, Children.onFilter = Identity.Identity . bake, Children.onQuantity = Identity.Identity . quantity}
      ref = Identity.runIdentity . Children.objectRefChildren Children.objectRefLeaves {Children.refFilter = Identity.Identity . bake, Children.refCondition = Identity.Identity . condition, Children.refNested = Identity.Identity . ref}
      condition = Identity.runIdentity . Children.conditionChildren Children.conditionLeaves {Children.conditionQuantity = Identity.Identity . quantity, Children.conditionNested = Identity.Identity . condition}
      quantity = bakeGranterQuantity granter
      bake = bakeGranterFilter granter
   in Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . effect, Children.modalCondition = Identity.Identity . condition}

-- CR 201.5a: bakeGranter's bake into an activated ability's costs and effects.
bakeGranterActivated :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
bakeGranterActivated granter a =
  let bake = Filter.bakeCost Binding.grantingPermanent granter
   in a
        { ActivatedAbility.cost = bake (ActivatedAbility.cost a),
          ActivatedAbility.costChoices = fmap (CostChoice.MkCostChoice . fmap bake . CostChoice.unwrap) (ActivatedAbility.costChoices a),
          ActivatedAbility.modal = bakeGranter granter (ActivatedAbility.modal a)
        }

-- CR 201.5a: bakeGranter's bake into a token's characteristic-defining
-- abilities, `creator` being the source of the ability that created it -- the
-- rule's own Gutter Grime example. Into the token's text (CR 111.3), so a copy
-- of the token names the same object (CR 707.2), and by id, so a creator
-- that has left the battlefield (CR 400.7) is found by no battlefield count
-- (Gutter Grime's ruling). data/scenarios' Gutter Grime files prove it.
--
-- Unprinted: the name anywhere else in a token's text, where this does not
-- descend. Parun.AbilitySlotLintSpec's "no token names its creator outside a
-- characteristic-defining ability" keeps it out of card data.
bakeCreator :: ObjectId.ObjectId -> Card.Type.Card -> Card.Type.Card
bakeCreator creator card =
  let onFace face = face {Face.characteristicPT = fmap (Identity.runIdentity . Children.characteristicPTChildren (Identity.Identity . bakeGranterQuantity creator)) (Face.characteristicPT face)}
   in card {Card.Type.faces = fmap onFace (Card.Type.faces card)}

-- bakeGranter's bake through a Quantity, however deep.
bakeGranterQuantity :: ObjectId.ObjectId -> Quantity.Type.Quantity -> Quantity.Type.Quantity
bakeGranterQuantity granter = Identity.runIdentity . Children.quantityChildren (Children.descendingQuantities (Identity.Identity . bakeGranterQuantity granter)) {Children.nest = Identity.Identity . bakeGranterFilter granter}

-- bakeGranter's bake of one Filter: the reserved slot named by id.
bakeGranterFilter :: ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
bakeGranterFilter granter = Filter.bakeBound Map.empty (Map.singleton Binding.grantingPermanent (Set.singleton granter)) Map.empty (const Nothing)

-- | CR 305.6: a land's intrinsic mana abilities, one per basic land type (the
-- ruling on Manascape Refractor), which a lend takes beside its printed ones.
intrinsicManaAbilitiesOf :: PC.ProjectedCharacteristics -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
intrinsicManaAbilitiesOf pc =
  fmap Mint.intrinsicManaAbility (Subtype.intrinsicManaOf pc)

-- | CR 605.1a / 606.2: whether a lend naming these kinds of activated ability,
-- Nothing for both of a division, takes this one.
lendsKind :: Maybe AbilityKind.AbilityKind -> Maybe LoyaltyKind.LoyaltyKind -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
lendsKind only loyalty a = Foldable.all (== (if ManaAbility.isManaAbility a then AbilityKind.ManaAbility else AbilityKind.NonManaAbility)) only && Foldable.all (== LoyaltyAbility.loyaltyKindOf (ActivatedAbility.cost a)) loyalty

-- | CR 611.2c / 608.2h: whether a RESOLVING lend from these cards freezes its
-- lenders' abilities as it resolves (Resolve.Common's expandGrant), its
-- Filter then read against the resolution's slots, rather than walking its
-- zone afresh as the layer applies.
freezesLend :: LentCards.LentCards -> Bool
freezesLend from = case from of
  LentCards.InExile -> False
  LentCards.TopOfYourLibrary -> False
  LentCards.InGraveyards -> False
  LentCards.OnTheBattlefield -> True
  LentCards.Bound -> True

-- | CR 702.1 / 702.1d: the keywords a lend takes off a lender with these
-- characteristics, its own and those it was itself lent, each named for
-- `lender` as a named ability is (Binding.acquiredFrom) and gaining the lend's
-- restrictions. One lent without its triggered abilities passes on none. The
-- scenarios marvin-murderous-mimic/marvin-equips-for-less-with-a-plate-armor-trazyn-has
-- and grell-philosopher-s-horror-equips-for-less-with-a-plate-armor-trazyn-has
-- prove the second half, for a static lend and a resolving one.
lentKeywordsOf :: Bool -> [ActivationRestriction.ActivationRestriction] -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> [LentKeyword.LentKeyword]
lentKeywordsOf triggered extra lender pc =
  let own = fmap (\(k, n) -> LentKeyword.MkLentKeyword k n (Binding.acquiredFrom lender Nothing) triggered extra) (Map.toAscList (PC.keywords pc))
      relent l =
        l
          { LentKeyword.lender = Binding.acquiredFrom lender (Just (LentKeyword.lender l)),
            LentKeyword.triggered = triggered && LentKeyword.triggered l,
            LentKeyword.restrictions = LentKeyword.restrictions l <> extra
          }
   in filter (\l -> Keyword.lends (LentKeyword.triggered l) (LentKeyword.keyword l) (LentKeyword.instances l)) (own <> fmap relent (PC.lentKeywords pc))

-- CR 113.2c / 201.5a / 607.5: an activated ability `src` grants `receiver`,
-- named for its granter (Binding.acquiredFrom) where another object lends it,
-- a rider counts its activations or a quantity of it reads the granter by
-- slot (readsGranter). An ability a resolving lend named (Resolve.Common's
-- expandGrant) keeps that name on every receiver: CR 609.4b's "those abilities"
-- (ActivationScope.lentBy) reads the resolving ability off it, and
-- Binding.firstGranter the first granter. The scenarios
-- grell-philosopher-s-horror-pays-a-lent-ability-as-any-color-with-blue and
-- quicksilver-elemental-counts-the-arrows-on-the-aura-that-granted-a-gained-ability
-- prove it.
namedForGranter :: ObjectId.ObjectId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
namedForGranter src receiver a
  | Foldable.any Binding.isAcquired (ActivatedAbility.name a) = a
  | src /= receiver || Keyword.countsActivations a || readsGranter (ActivatedAbility.modal a) = a {ActivatedAbility.name = Just (Binding.acquiredFrom src (ActivatedAbility.name a))}
  | otherwise = a

-- CR 602.1b: a player ability `src` grants `receiver`, renamed as
-- namedForGranter renames the activated ability whose cost it modifies: The
-- Dominion Bracelet's "This ability costs {X} less to activate". One a
-- resolving lend named (lentCostRows) is left alone, as its ability is, and so
-- is a keyword's, as GainLentKeyword leaves the keyword's own name.
costRowForGranter :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerStaticAbility.PlayerStaticAbility -> PlayerStaticAbility.PlayerStaticAbility
costRowForGranter src receiver row = case costInstruction row of
  Just (_, criteria) | src /= receiver && Maybe.isNothing (ActivationCriteria.grantedBy criteria) && not (Foldable.any Binding.isAcquired (ActivationCriteria.whichAbility criteria)) -> lentCostRow src row
  _ -> row

-- CR 602.1b: the modifier and criteria of a player ability that is an
-- instruction of one of its source's activated abilities (Filter.ofThisAbility);
-- Nothing for one that is an ability of its own.
costInstruction :: PlayerStaticAbility.PlayerStaticAbility -> Maybe (CostModifier.CostModifier, ActivationCriteria.ActivationCriteria Keyword.Type.Keyword)
costInstruction row = case PlayerStaticAbility.effect row of
  PlayerEffect.Type.ModifyCost modifier
    | CostSubject.Activations criteria <- CostModifier.subject modifier,
      CostModifier.matching modifier == Filter.Type.IsSource,
      Filter.ofThisAbility criteria ->
        Just (modifier, criteria)
  _ -> Nothing

-- CR 602.1b: a cost instruction naming its ability as that ability is named
-- once lent from `lender` (Binding.acquiredFrom), an unnamed keyword's
-- included; any other player ability as it is.
lentCostRow :: ObjectId.ObjectId -> PlayerStaticAbility.PlayerStaticAbility -> PlayerStaticAbility.PlayerStaticAbility
lentCostRow lender row = case costInstruction row of
  Just (modifier, criteria) -> row {PlayerStaticAbility.effect = PlayerEffect.Type.ModifyCost modifier {CostModifier.subject = CostSubject.Activations criteria {ActivationCriteria.whichAbility = Just (Binding.acquiredFrom lender (ActivationCriteria.whichAbility criteria))}}}
  Nothing -> row

-- | CR 602.1b: the cost instructions among `pc`'s player abilities, printed and
-- granted, that go with the activated abilities and keywords `lender` lends,
-- each already named for it: what Modification.GainCardAbilities lends beside
-- them. One whose ability is not lent, as when the lender has lost it (CR
-- 613.1f), stays behind. The scenarios
-- grell-philosopher-s-horror-gains-nothing-from-a-stripped-* prove it.
lentCostRows :: ObjectId.ObjectId -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [LentKeyword.LentKeyword] -> PC.ProjectedCharacteristics -> [PlayerStaticAbility.PlayerStaticAbility]
lentCostRows lender abilities keywords pc =
  let instructs criteria name keyword =
        name == ActivationCriteria.whichAbility criteria
          && Foldable.all (\designator -> Foldable.any (Keyword.designates designator) keyword) (ActivationCriteria.grantedBy criteria)
      isLent (_, criteria) =
        Foldable.any (\a -> instructs criteria (ActivatedAbility.name a) (ActivatedAbility.keyword a)) abilities
          || Foldable.any (\k -> instructs criteria (Just (LentKeyword.lender k)) (Just (LentKeyword.keyword k))) keywords
   in filter (Foldable.any isLent . costInstruction) (fmap (lentCostRow lender) (PC.playerAbilities pc <> fmap snd (PC.grantedPlayerAbilities pc)))

-- CR 201.5a / 608.2h: whether the granted ability reads its granter by slot
-- (Binding.grantingPermanent) -- in a quantity, a player reference or an
-- effect's own slot -- which only a binding answers, off its last known
-- information once the granter has left. data/scenarios' Archery Training
-- files prove the quantity and its Grothama, All-Devouring files the slot.
readsGranter :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
readsGranter =
  let effect = Children.effectChildren Children.effectLeaves {Children.onEffect = effect, Children.onQuantity = quantity, Children.onPlayer = mentions . QuantitySlot.playerRefSlots, Children.onSlot = mentions . Set.singleton}
      condition = Children.conditionChildren Children.conditionLeaves {Children.conditionQuantity = quantity, Children.conditionNested = condition}
      quantity = mentions . QuantitySlot.slots
      mentions = Const.Const . Monoid.Any . Set.member Binding.grantingPermanent
   in Monoid.getAny . Const.getConst . Children.modalChildren Children.modalLeaves {Children.modalEffect = effect, Children.modalCondition = condition}

-- One grant, dropped when CR 205.3d refuses it. The refusal is proved at the
-- land-type direction (Parun.ProjectionSpec's Synthetic Marsh Song case) and is a
-- regression fence at the creature-type one, where every grant in data/cards
-- names creatures in its affected set (Turn to Frog, Slivdrazi Monstrosity) or
-- gives the Creature card type in the same effect (Life and Limb, Grist), which
-- `types` already accounts for.
gainSubtype :: Set.Set CardType.CardType -> Subtype.Type.Subtype -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
gainSubtype types s pc
  | View.correspondsTo types s = pc {PC.subtypes = Set.insert s (PC.subtypes pc)}
  | otherwise = pc

-- The same refusal over a whole set, for the grants that write a family's list
-- at once.
--
-- A regression fence rather than a proved behaviour: neutering it leaves the
-- whole suite green, because no caller can reach an object CR 205.3d refuses.
-- Maskwood Nexus names creatures in its affected set and Omo lands, and every
-- printed changeling is a creature or Kindred card, both of which correlate.
gainableSubtypes :: Set.Set CardType.CardType -> Set.Set Subtype.Type.Subtype -> Set.Set Subtype.Type.Subtype
gainableSubtypes types = Set.filter (View.correspondsTo types)

-- The card types one modification leaves an object with, factored out of the two
-- layer-4 arms above that write them so applyModification's own answer and the
-- whole-unit answer CR 205.3d needs cannot drift apart.
--
-- Exhaustive rather than defaulting, for modificationWrites' reason: a new arm
-- that wrote card types and was not named here would be silently invisible to CR
-- 205.3d, and -Werror names it only while the case is total.
cardTypesAfter :: Rewrite.Modification -> Set.Set CardType.CardType -> Set.Set CardType.CardType
cardTypesAfter m types = case m of
  -- CR 205.1b's add: the object keeps the card types it had. CR 205.1a's set:
  -- the new type replaces the existing ones bar the two named exceptions.
  Modification.CardType mode t -> case mode of
    ChangeMode.InAddition -> Set.insert t types
    ChangeMode.Replace -> Set.insert t (Set.filter View.retainedThroughCardTypeSet types)
  -- CR 205.1a's removal: this one type goes and the rest stay. No instant/sorcery
  -- exception, which rule 205.1a states of the SET alone.
  Modification.LoseCardType t -> Set.delete t types
  Modification.GainKeyword _ -> types
  Modification.GainKeywordAtManaCost _ -> types
  Modification.GainEnchant _ -> types
  Modification.LoseEnchant _ -> types
  Modification.GainCastingPermission _ -> types
  Modification.GainAbility _ -> types
  Modification.GainAbilitiesOfSource _ -> types
  Modification.GainKeywordsAmong {} -> types
  Modification.GainCardAbilities _ -> types
  Modification.GainLentKeyword _ -> types
  Modification.GainAbilitiesOfStickers _ -> types
  Modification.LoseAllAbilities _ -> types
  Modification.LoseNamedAbility _ -> types
  Modification.LoseKeyword _ -> types
  Modification.LoseKeywordFamily _ -> types
  Modification.CantHaveKeyword _ -> types
  Modification.SetBasePowerToughness {} -> types
  Modification.ModifyPowerToughness {} -> types
  Modification.SwitchPowerToughness -> types
  Modification.AssignCombatDamage _ -> types
  Modification.AssignCombatDamageAs {} -> types
  Modification.GrantsController _ -> types
  Modification.TapsCounting {} -> types
  Modification.Intensify _ -> types
  Modification.LoyaltyIsToughness -> types
  Modification.NotesExiled -> types
  Modification.LethalDamage _ -> types
  Modification.Goaded _ -> types
  Modification.LandSubtype {} -> types
  Modification.ChosenSubtype {} -> types
  Modification.CreatureSubtype {} -> types
  Modification.AddEverySubtype _ -> types
  Modification.LoseEverySubtype _ -> types
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> types
  Modification.Subtype {} -> types
  Modification.RemoveSubtype _ -> types
  Modification.ChangeWord {} -> types
  Modification.ChosenColorWord -> types
  -- CR 612.1 / 612.5: the text box moves and the type line does not.
  Modification.ExchangeTextBoxes -> types
  Modification.AddNamesMatching _ -> types
  Modification.SetName _ -> types
  Modification.InsertNameWords _ -> types
  -- CR 612.6 does write the type line, but off a card this function cannot
  -- see; nothing else in the one producer's effect grants a subtype.
  Modification.HasFullText _ -> types
  Modification.AddSupertype _ -> types
  Modification.RemoveSupertype _ -> types
  Modification.Colors {} -> types
  Modification.ChosenColor _ -> types
  Modification.SetController _ -> types
  Modification.SetControllerToSource _ -> types

-- CR 612.5: the text boxes the stored exchange timestamped `stamp` took, by the
-- object each went to; Nothing where no exchange has that timestamp.
boxesStampedAt :: Timestamp.Timestamp -> GameState.GameState -> Maybe (Map.Map ObjectId.ObjectId TextBox.TextBox)
boxesStampedAt stamp gs = ContinuousEffect.textBoxes =<< Foldable.find ((== stamp) . ContinuousEffect.timestamp) (StoredEffects.continuousEffects (GameState.stored gs))

-- CR 612.5: the text boxes an exchange beginning now puts on `objs`, each
-- object's under the other's id. Nothing for any other effect, and where the set
-- is not two objects: a side that was an illegal target leaves no exchange
-- (Exchange of Words' ruling).
--
-- Taken with the word changes CR 613.7 has applied to each, a temporary one
-- included, and kept until the exchange ends
-- (docs/decisions/an-exchanged-text-box-stays-as-the-exchange-took-it.md).
exchangedTextBoxes :: Rewrite.Modification -> [ObjectId.ObjectId] -> GameState.GameState -> Maybe (Map.Map ObjectId.ObjectId TextBox.TextBox)
exchangedTextBoxes m objs gs = case (m, objs) of
  (Modification.ExchangeTextBoxes, [a, b]) ->
    let cands = gather gs
        boxOf oid =
          TextBox.MkTextBox
            { TextBox.holder = maybe oid (TextBox.holder . snd) (Game.textBoxOn oid gs),
              TextBox.acquisition = maybe (Game.acquisitionOf oid gs) (TextBox.acquisition . snd) (Game.textBoxOn oid gs),
              TextBox.text = printedTextOf oid gs,
              TextBox.wordChanges = PC.wordChanges (fst (projectDeciding (<= Layer.Text) cands oid gs))
            }
     in Just (Map.fromList [(a, boxOf b), (b, boxOf a)])
  _ -> Nothing

-- CR 612.5: replace every text-box characteristic of `pc` with `from`'s. The
-- name, mana cost, colour, type line and P/T box are untouched, which is what
-- separates rule 612 from a copy effect (CR 707) and from CR 612.6's full
-- text.
--
-- PC.textChangedKeywords takes the incoming keywords for ChangeWord's
-- reason: it is the keywords as layer 3 leaves them, and after this arm those
-- are exactly these.
--
-- PC.wordChanges moves for the same reason: the word changes CR 613.7
-- applied to `from`'s text before this effect are part of the text that moves
-- (CR 612.5), and the ones this object's own text took go with that text.
-- textChangesAffecting reads the list back for the gather.
--
-- The four ability lists no other layer writes move here too, though an
-- exchange's are not read off the projection: each is gathered from the same
-- text box, through Parun.Engine.Projection.View.carriedOrFaceOf.
exchangeTextBoxFrom :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
exchangeTextBoxFrom from pc =
  pc
    { PC.keywords = PC.keywords from,
      -- The copiable ones, layer 6 lending the rest later. The scenario
      -- exchange-of-words-moves-the-book-of-vile-darkness-s-vecna-s-lent-prowess-to-a-bear
      -- proves it.
      PC.lentKeywords = PC.lentKeywords from,
      PC.wordChanges = PC.wordChanges from,
      PC.activatedAbilities = PC.activatedAbilities from,
      PC.triggeredAbilities = PC.triggeredAbilities from,
      -- CR 612.5: the text box holds the delayed declarations too.
      PC.delayedAbilities = PC.delayedAbilities from,
      PC.replacementEffects = PC.replacementEffects from,
      PC.enchant = PC.enchant from,
      PC.castingPermissions = PC.castingPermissions from,
      -- CR 604.3: a characteristic-defining ability is printed in the text box,
      -- so it moves with it. A regression fence rather than a proved behaviour:
      -- the one producer's test board uses two literal power/toughness boxes.
      PC.characteristicPT = PC.characteristicPT from,
      PC.textChangedKeywords = PC.keywords from,
      -- A regression fence: a payment is asked about as the permanent enters,
      -- before an exchange can reach it.
      PC.rewordedKeywords = PC.rewordedKeywords from,
      PC.staticAbilities = PC.staticAbilities from,
      PC.playerAbilities = PC.playerAbilities from,
      PC.specialActions = PC.specialActions from,
      PC.ruleAbilities = PC.ruleAbilities from,
      -- CR 207.5: the circled symbols are rules text, so they move with the
      -- box. A regression fence: no test exchanges a Cryptic Spires' text.
      PC.circled = PC.circled from,
      PC.characteristicColors = PC.characteristicColors from,
      PC.countsAsNamedFor = PC.countsAsNamedFor from
    }

-- CR 612.6: `from`'s full text over `pc` -- its text box as exchangeTextBoxFrom
-- moves one, plus the name, mana cost, colour, type line and power, toughness,
-- loyalty and defense boxes. A mana cost the card does not have is kept, per the
-- card's ruling that an undefined characteristic is not acquired.
--
-- The four ability lists exchangeTextBoxFrom moves are the card's too, and
-- PC.hasFullText marks them as this record's: nothing gathers them off the
-- copiable values, so withStaticGrants gathers the static abilities off this
-- record and fullTextOf hands the other three to their readers.
fullTextFrom :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
fullTextFrom from pc =
  (exchangeTextBoxFrom from pc)
    { PC.names = PC.names from,
      PC.manaCost = Foldable.asum [PC.manaCost from, PC.manaCost pc],
      PC.manaValue = maybe (PC.manaValue pc) (const (PC.manaValue from)) (PC.manaCost from),
      PC.colors = PC.colors from,
      PC.underlyingColors = PC.underlyingColors from,
      PC.supertypes = PC.supertypes from,
      PC.cardTypes = PC.cardTypes from,
      PC.subtypes = PC.subtypes from,
      PC.power = PC.power from,
      PC.toughness = PC.toughness from,
      PC.basePower = PC.basePower from,
      PC.baseToughness = PC.baseToughness from,
      PC.loyalty = PC.loyalty from,
      PC.defense = PC.defense from,
      PC.hasFullText = True
    }

-- CR 612.6: the finished projection of an object whose text a full-text effect
-- replaced, which is where the three lists read after the layers (CR 613.10,
-- 613.11 and 116.2) are the card's it read -- Nothing for every other object,
-- whose lists are its copiable values'. Projected only for an object whose own
-- static ability can give it full text: CR 612.6 names the one card that does,
-- Volrath's Shapeshifter, and it gives it to itself.
fullTextOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PC.ProjectedCharacteristics
fullTextOf oid gs = fullTextGiven (View.carriedOrFaceOf oid gs) oid gs

-- fullTextOf for a caller already holding the object's View.carriedOrFaceOf.
fullTextGiven :: Either (Maybe (Face.Face Card.Type.Card)) PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe PC.ProjectedCharacteristics
fullTextGiven carried oid gs =
  if givesFullText carried
    then let pc = project oid gs in if PC.hasFullText pc then Just pc else Nothing
    else Nothing

-- Does this object's own rules text hold CR 612.6's effect, whether or not its
-- condition holds?
mayHaveFullText :: ObjectId.ObjectId -> GameState.GameState -> Bool
mayHaveFullText oid gs = givesFullText (View.carriedOrFaceOf oid gs)

-- mayHaveFullText of a text box. Its written static abilities alone: no keyword
-- mints this effect (Keyword.mintedStaticAbilitiesOf).
givesFullText :: Either (Maybe (Face.Face Card.Type.Card)) PC.ProjectedCharacteristics -> Bool
givesFullText carried =
  let gives m = case m of
        Modification.HasFullText _ -> True
        _ -> False
   in Foldable.any (Foldable.any gives . StaticAbility.modifications) (either (foldMap Face.staticAbilities) PC.staticAbilities carried)

-- CR 613.11: the rule-affecting abilities the object's rules text gives it --
-- the copiable values' (View.copiableRuleAbilitiesOf), or CR 612.6's card's.
-- Parun.ProjectionSpec's "CR 612.6 the Shapeshifter as Silent Arbiter bounds the
-- attack" proves the second.
ruleAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> RuleAbilities.RuleAbilities
ruleAbilitiesOf oid gs = maybe (View.copiableRuleAbilitiesOf oid gs) PC.ruleAbilities (fullTextOf oid gs)

-- CR 116.2: ruleAbilitiesOf's shape for special actions. Parun.ProjectionSpec's
-- "CR 612.6 the Shapeshifter as Leonin Arbiter offers its {2}" proves the
-- full-text read.
--
-- CR 613.1f: an object whose abilities a layer-6 wipe removed grants none, in
-- any zone. The fold's flag is asked only when there is an action to take away,
-- so an object granting none costs no projection. data/scenarios/special-action/cr-613-1f-a-circling-vultures-*.json
-- proves it.
specialActionsOf :: ObjectId.ObjectId -> GameState.GameState -> [SpecialAction.SpecialAction (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
specialActionsOf oid gs = case maybe (View.copiableSpecialActionsOf oid gs) PC.specialActions (fullTextOf oid gs) of
  [] -> []
  actions -> if Set.member AbilityKind.NonManaAbility (PC.lostAbilities (project oid gs)) then [] else actions

-- CR 612.1: the word swaps a reader outside the fold applies to what
-- ruleAbilitiesOf, specialActionsOf or PlayerEffect.playerAbilitiesOf handed
-- it -- none for CR 612.6's full text, whose lists the fold has already
-- rewritten in CR 613.7 order, and textChangesAffecting's for the copiable
-- lists, which no fold touched. Parun.ProjectionSpec's "CR 612.6 two Hacks
-- rewrite the Shapeshifter's Glacial Crasher gate once" proves the first.
readerTextChanges :: ObjectId.ObjectId -> GameState.GameState -> [(TextWord.TextWord, TextWord.TextWord)]
readerTextChanges oid gs = if Maybe.isJust (fullTextOf oid gs) then [] else textChangesAffecting oid gs

-- CR 305.7's strip, shared by both modifications that set a land's subtype. It
-- does the subtype and ability clauses; the new basic type's mana ability rides
-- the subtype and is read at the mana call site (CR 305.6). An ability landing on
-- OTHER objects is dropped from the gathered list instead (landTypesSettled).
--
-- CR 305.7's copiable-effects clause needs nothing beyond this one strip: the
-- fold is SEEDED from copiableCharacteristics (CR 613.2c), so an ability a layer-1
-- copy effect gave the land is in these lists by the time layer 4 runs, and goes
-- with the printed text rather than surviving it. Proved by Parun.CopySpec's "CR
-- 305.7 Blood Moon strips the abilities Vesuva copied from another land".
--
-- CR 205.3d gates the whole of it, strip included: both clauses of CR 305.7 are
-- about what happens to a LAND, so an object with no Land card type is left
-- exactly as it was rather than losing its abilities to a subtype it cannot
-- gain.
setLandSubtypeTo :: Set.Set CardType.CardType -> Subtype.Type.Subtype -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
setLandSubtypeTo types s pc
  | not (View.correspondsTo types s) = pc
  | otherwise =
      pc
        { PC.subtypes = Set.insert s (Set.filter (not . Subtype.isLandType) (PC.subtypes pc)),
          PC.lostRulesText = True,
          PC.keywords = Map.empty,
          PC.rewordedKeywords = Map.empty,
          -- Unproven: no board in the pool makes Vecna a land.
          PC.lentKeywords = [],
          PC.characteristicPT = Nothing,
          PC.characteristicColors = Nothing,
          PC.countsAsNamedFor = Set.empty,
          PC.activatedAbilities = [],
          PC.replacementEffects = [],
          PC.triggeredAbilities = [],
          -- CR 305.7's strip reaches an enchant ability for CR 613.1f's reason
          -- above. Unproven for the same reason: no board in the pool sets the
          -- land subtype of a permanent that has one.
          PC.enchant = [],
          -- CR 601.3's permission is an ability too; unproven for the same reason.
          PC.castingPermissions = []
        }

-- CR 613.4b: layer 7b establishes base P/T, so an object with no printed P/T
-- gains it. Contrast addPT (7c), which only modifies.
setPT :: Maybe Integer -> Maybe Integer -> Maybe Integer
setPT base new = case (base, new) of
  (_, Just n) -> Just n
  (Just b, Nothing) -> Just b
  (Nothing, Nothing) -> Nothing

-- Layer 7c adds; an unevaluable delta leaves the value, a land stays without.
--
-- The (Nothing, _) arm is CR 208.3a's noncreature permanent, whose premise is
-- the other one: noncreaturePT runs at the END of the fold, so a noncreature's
-- mid-fold power is still its printed one and only an object with no printed box
-- reaches here. A CREATURE with no power is rule 208.5's premise instead, and
-- projectDeciding's noValueAt has already substituted its 0 by the time layer 7c
-- runs -- on BOTH accumulators the fold applies an effect to, `seeded` for the
-- projected object and `snapshot` for every other one on the running board, so
-- no creature reaches this arm.
addPT :: Maybe Integer -> Maybe Integer -> Maybe Integer
addPT base delta = case (base, delta) of
  (Just b, Just d) -> Just (b + d)
  (Just b, Nothing) -> Just b
  (Nothing, _) -> Nothing

-- One layer's worth of a continuous effect. Projection-internal; not a domain
-- type.
data Gathered = MkGathered
  { -- Which effect this part belongs to: Just (source, the ability's index) for a
    -- static ability, Nothing otherwise. CR 613.6's affected-set decision is
    -- keyed on this pair and reused (projectWith).
    gEffect :: !(Maybe (ObjectId.ObjectId, Natural.Type.Natural)),
    gSource :: ObjectId.ObjectId,
    gAffected :: Affected.Affected,
    gLayer :: Layer.Layer,
    -- CR 613.6's decision point: the lowest layer reached by any part of this
    -- part's effect. A caller outside the fold carries it rather than re-deriving
    -- it at the wrong layer. Equal to gLayer for a one-part effect.
    gLowest :: Layer.Layer,
    gTimestamp :: Timestamp.Timestamp,
    -- CR 613.3: from a characteristic-defining ability, so applied before
    -- every other effect in its layer (StaticAbility.characteristicDefining).
    gDefining :: Bool,
    -- CR 122.1 / 613.7c: from a counter, which is not an effect, so CR 613.8a
    -- never makes it or anything else wait on it.
    gCounter :: Bool,
    -- CR 305.7: from a static ability in a battlefield permanent's own rules
    -- text, which setting that permanent's land subtype removes.
    gRulesText :: Bool,
    -- Where landTypesSettled's walk applied this part's effect in layer 4 (CR
    -- 613.8c); Nothing for another layer's part, or where no walk was needed.
    -- A regression fence for the answer: a fold deriving the order again finds
    -- the same one on every board in the suite (2026-12-23), at more cost.
    gOrder :: Maybe Int,
    gModification :: Rewrite.Modification,
    -- The ability's "as long as" clause (CR 611.3a), as gatherStatic asked it,
    -- so conditionHolds can ask it again of a peer; Nothing for an
    -- unconditional effect.
    gClause :: Maybe Condition.Type.Condition
  }

-- CR 801.16: the sources of the continuous effects applying to any of these
-- objects, each once -- the candidates Parun.Engine.Event.Trigger.loopShapers
-- asks about. Read against each object's whole projection; an object no longer
-- in the game contributes nothing.
effectSourcesOn :: [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
effectSourcesOn oids gs =
  let cands = gather gs
      applies oid c = affects (gSource c) oid (gAffected c) (project oid gs) gs
   in ListUtils.nubOrd
        ( do
            oid <- oids
            Monad.guard (Maybe.isJust (Map.lookup oid (GameState.objects gs)))
            c <- cands
            Monad.guard (applies oid c)
            pure (gSource c)
        )

-- CR 400.7b: the parts OTHER objects' static abilities apply to `oid` right
-- now, each with its source and the timestamp CR 613.7a gave it -- what a
-- permanent spell is being granted as it resolves (Parun.Engine.Stack.carryGrants).
-- A stored effect (gEffect Nothing) is CR 400.7a's question, not this one's.
staticPartsOn :: ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, Timestamp.Timestamp, Rewrite.Modification)]
staticPartsOn oid gs =
  let pc = project oid gs
   in do
        c <- gather gs
        Just (src, _) <- [gEffect c]
        Monad.guard (src /= oid)
        Monad.guard (affects src oid (gAffected c) pc gs)
        pure (src, gTimestamp c, gModification c)

-- CR 611.2c / 613: does the effect from `source` apply to `oid`, given the
-- PARTIAL projection built by the layers below this one? CR 109.5: an
-- affected-set filter's "you" is the SOURCE's controller. For callers OUTSIDE the
-- layer fold; a caller inside wants affectsGiven with its own layer's bound.
affects :: ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> PC.ProjectedCharacteristics -> GameState.GameState -> Bool
affects source oid a partial gs = affectsGiven (fullView gs) source oid a partial gs

-- affects for a caller asking it ONCE PER CANDIDATE against a board it already
-- walked: one whole-board projection and one grant walk for the loop, where
-- `affects` takes a fresh projection and two grant walks per candidate. The
-- board and grants are the caller's thunks, so a loop that never reaches a
-- candidate pays for neither.
affectsOn :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [View.ControlGrant] -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> GameState.GameState -> Bool
affectsOn = affectsOnFramed id

-- affectsOn through affectsFramed's `frame`.
affectsOnFramed :: (Filter.Context -> Filter.Context) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [View.ControlGrant] -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> GameState.GameState -> Bool
affectsOnFramed frame pcs grants source oid a gs = affectsFramed frame grants (fullViewGiven pcs grants gs) source oid a (projectGiven pcs oid gs) gs

-- affects for a caller asking about ONE object under many sources: the
-- object's projection is the caller's, taken once, and the grant walk is shared
-- across the sources.
affectsUnder :: [View.ControlGrant] -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> PC.ProjectedCharacteristics -> GameState.GameState -> Bool
affectsUnder grants source oid a partial gs = affectsWith grants (fullViewGiven Map.empty grants gs) source oid a partial gs

-- affects with the reader for the objects a filter reaches past the candidate --
-- an ATTACHED candidate's host and the permanents attached TO a candidate (CR
-- 701.3a, CR 303.4b), the CR 702.178a gate's board -- which
-- every caller has to pick at the same depth as `partial`. See
-- viewOfCharacteristics for why the depths must agree.
affectsGiven :: Count.ViewOf -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> PC.ProjectedCharacteristics -> GameState.GameState -> Bool
affectsGiven peers source oid a partial gs = affectsWith (View.controlGrants gs) peers source oid a partial gs

-- affectsGiven with the grant list PRECOMPUTED: every arm below reads the
-- source's controller for CR 109.5's "you", and most read the candidate's too,
-- so a caller asking this per (effect, object) pair -- the layer fold -- would
-- otherwise take two controlGrants walks per pair.
affectsWith :: [View.ControlGrant] -> Count.ViewOf -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> PC.ProjectedCharacteristics -> GameState.GameState -> Bool
affectsWith = affectsFramed id

-- affectsWith with the matching Context passed through `frame` first, for a
-- carrier holding a number its affected set compares against
-- (Parun.Types.AffectedUnless's `amount`, read by the EnclosingAmount operand).
affectsFramed :: (Filter.Context -> Filter.Context) -> [View.ControlGrant] -> Count.ViewOf -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> PC.ProjectedCharacteristics -> GameState.GameState -> Bool
affectsFramed frame grants peers source oid a partial gs =
  -- Asked first: the filter would sweep the battlefield for each candidate's
  -- attachments, the square of the board a projection.
  (not (namesHost a) || Game.hostOf source gs == Just oid)
    && affectsCandidate
      frame
      grants
      peers
      source
      oid
      a
      (View.viewOfCharacteristics peers oid partial (View.controllerOfGiven grants oid gs) (View.countersOf oid gs) gs)
      (Set.member oid (GameState.battlefield gs))
      -- CR 801.10: a static ability's effect reaches only objects within its
      -- controller's range of influence. Parun.RangeOfInfluenceSpec's "CR 801.10 a
      -- static ability does not reach a permanent outside its controller's range"
      -- proves it.
      (View.inSourceRangeGiven grants source oid gs)
      gs

-- Can only what its source is attached to be in this affected set (CR 303.4b,
-- 301.5a): one of its filter's conjuncts is "enchanted" or "equipped", the
-- source being among what is attached?
namesHost :: Affected.Affected -> Bool
namesHost a =
  let hosts f = case f of
        Filter.Type.HasAttached attacher -> Filter.confinedToSource attacher
        Filter.Type.And fs -> Foldable.any hosts fs
        _ -> False
   in case a of
        Affected.Matching f -> hosts f
        Affected.MatchingAnywhere f -> hosts f
        Affected.MatchingOffBattlefield f _ _ -> hosts f
        Affected.TheseObjects _ -> False
        Affected.Attached -> False
        Affected.AttachedPlayerControls _ -> False
        Affected.PlayedThisWay _ -> False

-- affectsFramed with the candidate's reads supplied: its characteristics view
-- (the controller inside it), whether it is on the battlefield, and whether it
-- is within CR 801.10's reach. affectsFramed supplies the live object's;
-- departedDamageColors a departed one's last known information (CR 113.7a), so
-- the one set of arms answers both.
affectsCandidate :: (Filter.Context -> Filter.Context) -> [View.ControlGrant] -> Count.ViewOf -> ObjectId.ObjectId -> ObjectId.ObjectId -> Affected.Affected -> Filter.View -> Bool -> Bool -> GameState.GameState -> Bool
affectsCandidate frame grants peers source oid a view onBattlefield inReach gs =
  let -- CR 109.5: "you" is the SOURCE's controller, read as the planar team
      -- under CR 901.12c by the framed context (Filter.youIsTeam). Safe to
      -- force: controlGrants consults no liveness gate and so cannot re-enter
      -- this function.
      perspective = View.controllerOfGiven grants source gs
      framedContext = frame (affectedContext peers source perspective gs)
      matchesForSome = Filter.matches framedContext view
      -- CR 611.3a / 109.5: the number the set's EnclosingAmount operand compares
      -- against, live and for the source, as CombatRestriction.amountFrame reads
      -- a restriction's.
      -- data/scenarios/abaddon-the-despoiler-* prove it.
      amountFramed amount = case amount of
        Nothing -> framedContext
        Just quantity -> framedContext {Filter.slotAmount = const (Quantity.evaluate peers framedContext gs source quantity)}
      -- CR 611.3a: an OfEachOtherCandidate operand compares against
      -- the other permanents the set would hold were the comparison absent,
      -- read through `peers` at the candidate's depth, as
      -- Filter.amongCandidates gathers a choice's pool. Favor of the Mighty's
      -- data/scenarios/favor-of-the-mighty-* prove it.
      matchesOnBattlefield f
        | Filter.comparesCandidates f =
            let context = frame (affectedContext peers source perspective gs)
                admitted = context {Filter.candidateMeasures = Just Map.empty}
                pool = Map.fromList $ do
                  other <- Set.toList (GameState.battlefield gs)
                  Monad.guard (other /= oid && View.inSourceRangeGiven grants source other gs)
                  Just peer <- [peers other]
                  Monad.guard (Filter.matches admitted peer f)
                  pure (other, peer)
             in Filter.matches context {Filter.candidateMeasures = Just pool} view f
        | otherwise = matchesForSome f
      -- CR 601.2i: the candidate is the turn's nth cast matching the Filter, on a
      -- turn the scope admits, as Parun.Engine.PlayerEffect.nthCast reads
      -- CostModifier.onlyNth: each earlier cast as it was cast (CR 608.2i), and
      -- POSITIONALLY (Game.castsBefore). A spell still being cast (Object.castFrom,
      -- CR 601.2a) follows every cast the log holds, so CR 601.2b offers a granted
      -- cost; a spell never cast (CR 707.10) matches nothing.
      -- Only casts the Filter admits count, as Wild-Magic Sorcerer's ruling
      -- (2021-07-23) reads the construction: its first spell from exile each
      -- turn has cascade "even if it's not the first spell you've cast that
      -- turn". data/scenarios/planechase/tardis-bay-* prove it, the heir
      -- planar controller's one the turn scope.
      nthCastFor framed f (TurnOrdinal.MkTurnOrdinal scope n) = case Foldable.asum [Game.castsBefore oid gs, Foldable.toList (Game.castsInLog (Turn.eventsThisTurn gs)) <$ (Object.castFrom =<< Game.lookupObject oid gs)] of
        Nothing -> False
        Just earlier ->
          let active = TurnRegisters.activePlayer (GameState.turn gs)
              admits context = maybe False (Turn.turnScopeAdmits (Count.scopePlayers peers context gs) gs scope active) (Filter.perspective context)
              -- CR 601.2a: the snapshot records no zone, and the cast put it on the stack.
              onStack cast' = cast' {Filter.zone = Just Zone.Stack}
              castMatches context cast = maybe False (\cast' -> Filter.matches context (onStack cast') f) (Count.snapshotView peers context gs (EventShape.SpellCast CastWindow.ThisTurn) (GameEvent.SpellCast cast))
           in admits framed && Filter.matches framed view f && Natural.length (filter (castMatches framed) earlier) + 1 == n
   in case a of
        -- CR 801.10 is asked of this stored set as the resolution fixes it (CR
        -- 611.2c), by Parun.Engine.Resolve.Slots.battlefieldMatching.
        Affected.TheseObjects s -> Set.member oid s
        -- CR 303.4m: read the SOURCE's attachment, not the candidate's. An unattached
        -- source, or one attached to a player, names no object (CR 702.5d's
        -- enchant-player Auras go through AttachedPlayerControls below).
        Affected.Attached -> Game.hostOf source gs == Just oid && inReach
        Affected.Matching f ->
          onBattlefield
            && inReach
            && matchesOnBattlefield f
        -- Matching's body without the battlefield conjunct.
        Affected.MatchingAnywhere f -> inReach && matchesForSome f
        -- Matching's body with that conjunct NEGATED rather than dropped.
        Affected.MatchingOffBattlefield f onlyNth amount ->
          not onBattlefield
            && inReach
            && maybe (Filter.matches (amountFramed amount) view f) (nthCastFor (amountFramed amount) f) onlyNth
        -- CR 303.4b / 303.4m: the source's attachment again, read for the PLAYER it
        -- names. The Filter's perspective stays the source's controller (CR 109.5), not
        -- the enchanted player's.
        --
        -- The FINISHED control answer, layer 2 included -- which is not what
        -- Projection.View.controlNames' arm reads, and deliberately so. This one
        -- answers for the layers AFTER 2 (CR 613.8a confines a dependency to one
        -- layer), where the controller a candidate has is the one layer 2 left it; a
        -- control grant reading its own output is what CR 613.8b's ordering is for,
        -- and Projection.View.layerTwo does that ordering there. So the two arms differ exactly on
        -- a candidate this source itself takes, and neither is the other's bug.
        Affected.AttachedPlayerControls f -> case Game.enchantedPlayerOf source gs of
          Just pid ->
            onBattlefield
              && Filter.controller view == Just pid
              && inReach
              && Filter.matches (frame (affectedContext peers source perspective gs)) view f
          Nothing -> False
        -- CR 611.3d: a rider, applied by storing it (Event.permissionRiders) and never
        -- derived, so a projection's own read of the template names nothing.
        Affected.PlayedThisWay _ -> False

-- The Filter.Context an affected set is matched through: CR 109.5's "you" is the
-- source's controller, and CR 607.2d's link puts the SOURCE's choices beside it
-- (SourceContext.sourceContext), since the ability that chose and the affected
-- clause that reads the choice are printed on the one permanent. Read off the
-- OBJECT and not its card: ObjectChoices.colors is per-incarnation, and CR 707.6
-- leaves a copy to make its own choice, so two permanents of the one printing
-- answer differently.
--
-- The source's measures, counters and names (CR 201.2a) ride `peers`, the
-- reader at the candidate's depth: in the layer fold, the layers before the
-- effect's own (projectUpTo), so the read cannot reach the effect it frames.
-- Two goads (CR 613.11, after every layer) are the writers: Baeloth Barrityl,
-- Entertainer's of the measures, which
-- data/scenarios/goad/baeloth-barrityl-entertainer-makes-a-treasure-only-for-the-goaded-creature-that-dies.json
-- proves, and Mocking Doppelganger's of the names, which
-- data/scenarios/mocking-doppelganger-goads-the-creatures-it-is-named-like.json
-- proves.
affectedContext :: Count.ViewOf -> ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Filter.Context
affectedContext peers source perspective gs =
  let view = peers source
   in (SourceContext.sourceContext peers gs perspective source)
        { Filter.sourceMeasures = sourceMeasuresOf view,
          Filter.sourceCounters = Filter.counters <$> view,
          Filter.sourceNames = foldMap Filter.names view
        }

-- The characteristics view of an object: its CR 613 projection and its projected
-- controller (CR 613.1b; Nothing when the id is unknown). Rule 613.1 names no
-- zone, so a card in a hidden zone reads through this same view.
viewOfObject :: ObjectId.ObjectId -> GameState.GameState -> Filter.View
viewOfObject oid gs = viewOfObjectGiven Map.empty (View.controlGrants gs) oid gs

-- viewOfObject for a caller asking it of MANY objects of one state: one gather
-- and one grant walk shared by every object asked, each projected on demand --
-- projectAll's sharing without its whole-board eagerness, so a loop over a hand
-- or a graveyard pays for nothing on the battlefield. Bind the partial
-- application outside the loop, or nothing is shared.
viewsOf :: GameState.GameState -> ObjectId.ObjectId -> Filter.View
viewsOf gs =
  let cands = gather gs
      grants = View.controlGrants gs
      viewOf oid = View.viewOfCharacteristics (Just . viewOf) oid (projectFrom cands oid gs) (View.controllerOfGiven grants oid gs) (View.countersOf oid gs) gs
   in viewOf

-- The view of a phased-out permanent for an effect naming phased-out permanents
-- (CR 702.26b's "except"), Time and Tide's "all phased-out creatures": projected
-- as if it alone were phased in, through every effect not from another object's
-- static ability -- its own static abilities (a god's, CR 702.176a's impending
-- and 702.151b's reconfigure), the rules' own (CR 702.103b's bestow) and the
-- stored resolution effects already on it (CR 702.26e, 702.26f).
-- docs/decisions/which-effects-make-a-phased-out-permanent-a-creature.md has
-- the reading. Bind the partial application outside a loop, as viewsOf's.
--
-- A host that phased out after it did is put back beside it, so the permanent
-- still reads as attached (CR 702.26i): a reconfigure Equipment phased out
-- before its creature is still not a creature (CR 702.151b).
-- data/scenarios/phasing/time-and-tide-leaves-out-a-reconfigure-equipment-that-phased-out-before-its-host.json
-- proves it.
phasedOutViews :: GameState.GameState -> ObjectId.ObjectId -> Filter.View
phasedOutViews gs oid =
  let host = Game.lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf
      back = Set.fromList (oid : filter (\h -> Map.member h (GameState.phasedOut gs)) (Maybe.maybeToList host))
      present = gs {GameState.battlefield = GameState.battlefield gs <> back, GameState.phasedOut = Map.withoutKeys (GameState.phasedOut gs) back}
      own c = gSource c == oid || Maybe.isNothing (gEffect c)
      cands = filter own (gather present)
      grants = View.controlGrants present
      others = viewsOf gs
   in View.viewOfCharacteristics (Just . others) oid (projectFrom cands oid present) (View.controllerOfGiven grants oid present) (View.countersOf oid present) present

-- viewOfObject against a pre-projected board and a precomputed grant list. See
-- projectGiven for what the board is and when it is valid.
viewOfObjectGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [View.ControlGrant] -> ObjectId.ObjectId -> GameState.GameState -> Filter.View
viewOfObjectGiven pcs grants oid gs =
  -- A host, and an attacher, are read the same way this object is. Recursive, and
  -- safe for the reason viewOfCharacteristics gives: both attachment views are
  -- lazy, so the recursion is driven by a filter's own AttachedTo / HasAttached
  -- nesting, which is finite.
  View.viewOfCharacteristics (\host -> Just (viewOfObjectGiven pcs grants host gs)) oid (projectGiven pcs oid gs) (View.controllerOfGiven grants oid gs) (View.countersOf oid gs) gs

-- CR 112.2 / 601.2a: the view of a SPELL on the stack, whose controller is the
-- player who cast it. The caster is passed in rather than rediscovered, so a
-- caller reading GameEvent.SpellCast need not have seen the object land.
-- Characteristics come from the live projection, which is CR 601.2i's own order.
viewOfSpell :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.View
viewOfSpell caster oid gs = View.viewOfCharacteristics (fullView gs) oid (project oid gs) (Just caster) (View.countersOf oid gs) gs

-- CR 605.3b: the view of an activated ability that put nothing on the stack --
-- a mana ability, or one activated inside a die roll's window -- read as
-- viewOfSpell reads an ability that did: no characteristics, the activator its
-- controller (CR 602.2a), its facts and the mana in its activation cost (CR
-- 602.2b, Game.activationCost's reading), both passed in off the event, and its
-- source through CR 113.7a's last known information, as viewOfCharacteristics'
-- abilitySource. The record is playerView's with no player behind it.
viewOfUnstackedAbility :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityFacts.AbilityFacts -> Maybe ManaCost.ManaCost -> GameState.GameState -> Filter.View
viewOfUnstackedAbility activator source facts cost gs =
  (Filter.playerView activator)
    { Filter.playerIdentity = Nothing,
      Filter.controller = Just activator,
      Filter.activatedAbility = Just facts,
      Filter.activationCost = cost,
      Filter.ability = True,
      Filter.abilitySource = Count.orLastZoned (fullView gs) gs source
    }

-- The ViewOf for callers OUTSIDE the CR 613 layer fold; `viewUpTo` below is the
-- bounded counterpart for callers INSIDE it. Both are Count.ViewOf, so picking
-- the wrong one is a silent wrong answer, and a non-terminating one for a caller
-- inside the fold (see viewOfCharacteristics).
--
-- viewsOf's sharing: a Count folding over a board through one partial
-- application gathers once, not once per object; see #11528.
fullView :: GameState.GameState -> Count.ViewOf
fullView gs = let viewOf = viewsOf gs in Just . viewOf

-- fullView against a pre-projected board and a precomputed grant list, for a
-- reader that is handed one view per candidate of a loop (affectsOn).
fullViewGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [View.ControlGrant] -> GameState.GameState -> Count.ViewOf
fullViewGiven pcs grants gs oid = Just (viewOfObjectGiven pcs grants oid gs)

-- CR 113.7a / 608.2h: `fullView`, except that the one object named by `src` is
-- read from last known information once it no longer exists. Scoped to `src`
-- alone: the other object a resolving effect reads is its target, where CR 608.2b
-- wants the blank answer fullView gives. viewWithLastKnownAnywhere below is the
-- unscoped counterpart.
viewWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Count.ViewOf
viewWithLastKnown src gs oid =
  if oid == src
    then viewWithLastKnownAnywhere gs oid
    else fullView gs oid

-- CR 608.2h for EVERY id the reader is aimed at rather than for one named object:
-- what an intervening "if" wants, since CR 603.4's clause may be about the object
-- the EVENT named. Rule 702.100a's evolve is the case. viewWithLastKnown above is
-- this scoped to one id and delegates here; Parun.Engine.Resolve.Slots.effectViewOf
-- widens it again to every object a resolution's slots name.
--
-- Nothing when the object is gone and nothing was filed, which lands on the no-op
-- every caller gives an unevaluable quantity. Count.orLastKnown is the fallback,
-- and Count.lastKnownView says what the record answers.
viewWithLastKnownAnywhere :: GameState.GameState -> Count.ViewOf
viewWithLastKnownAnywhere gs = Count.orLastKnown (fullView gs) gs

-- CR 113.7a: the source of an ability, live or as it last existed, in the zone
-- it last existed in (CR 109.2's "creature" is a permanent). An object that has
-- left without a record reads as `viewOfObject`'s blank.
viewOfAbilitySource :: ObjectId.ObjectId -> GameState.GameState -> Filter.View
viewOfAbilitySource oid gs = Maybe.fromMaybe (viewOfObject oid gs) (Count.orLastZoned (fullView gs) gs oid)

-- CR 611.3a / 611.3b: the colours a departed object's damage is read as coming
-- from, `record` being its zoned last-known view -- its own colours under every
-- AsDamageSource change in effect NOW whose affected set admits the record, in
-- timestamp order (CR 613.7). Ghostly Flame's ruling (2004-10-04): the effect
-- applies whenever the damage is looked at, and once the Flame has left the
-- damage is its normal colour. So a record keeps no damage colour of its own
-- (Count.viewOfSnapshot). Proved for a permanent by
-- data/scenarios/ghostly-flame-gone-before-a-departed-black-permanents-damage-leaves-it-black.json
-- and ghostly-flame-arriving-after-a-red-permanent-departs-makes-its-damage-colorless.json,
-- and for a spell by ghostly-flame-makes-a-departed-red-spells-delayed-damage-colorless.json
-- and ghostly-flame-gone-before-a-departed-red-spells-delayed-damage-leaves-it-red.json.
--
-- The record goes through affectsCandidate, the arms affectsFramed asks of a
-- live object, with CR 801.10's range judged by the controller and the
-- protector (CR 801.2d) the record had (CR 113.7a); proved by
-- data/scenarios/ghostly-flame-does-not-reach-a-departed-permanent-outside-its-controllers-range.json,
-- ghostly-flame-reaches-a-departed-permanent-inside-its-controllers-range.json
-- and ghostly-flame-reaches-a-departed-battle-through-its-protector.json.
-- Unprinted: an AsDamageSource change over an nth-cast set, whose departed
-- spell's ordinal no card reads; Parun.CardSpec's "no card writes an
-- AsDamageSource colour change over an nth-cast affected set" keeps it out of
-- card data.
departedDamageColors :: GameState.GameState -> ObjectId.ObjectId -> Filter.View -> Set.Set Color.Color
departedDamageColors gs oid record =
  let grants = View.controlGrants gs
      ctrl o = if o == oid then Filter.controller record else View.controllerOfGiven grants o gs
      protector o = if o == oid then Filter.protector record else Battle.protectorOf o gs
      admitted c =
        affectsCandidate
          id
          grants
          (fullView gs)
          (gSource c)
          oid
          (gAffected c)
          record
          (Filter.zone record == Just Zone.Battlefield)
          (View.inSourceRangeUnder ctrl protector (gSource c) oid gs)
          gs
      step cs c = case gModification c of
        Modification.Colors ColorScope.AsDamageSource mode new | admitted c -> withColors mode new cs
        _ -> cs
   in Foldable.foldl' step (Filter.colors record) (List.sortOn gTimestamp (gather gs))

-- `context` with every SLOT-derived field filled from one map of what each
-- slot names (Parun.Engine.Binding.recipientsBySlot): the objects, the players,
-- and what the board says about those objects -- CR 201.2a's names, CR 110.2's
-- controllers, CR 205.3m's creature types, CR 208.1's toughness and CR
-- 303.4b's host's controller. The slot-derived half of what
-- Parun.Engine.SourceContext.framedBy is for the source: one filler, so a
-- target slot's filter (Parun.Engine.Target.slotContext), a resolution's
-- (Parun.Engine.Resolve.Slots.effectContext), CR 603.4's two intervening-"if"
-- checks, a cost's candidate pools and a waiting replacement cannot answer
-- "that creature" differently.
--
-- Through CR 608.2h's last-known reader, because a bound object is a reference
-- the spell or ability already made: Bifurcate's creature may have left by the
-- time its search runs, Heirloom Blade's has died (CR 603.10a), Harness the
-- Storm's spell may have been countered, and Unbury's departed target still
-- lends its creature types to the one that stayed. Not the HOST's
-- controller, which is read live off the battlefield -- "the permanent the
-- Aura is attached to" is a question about the board now, and a host that has
-- left or phased out gives an empty set, as Filter.attachedToView does; and the
-- PROJECTED controller (CR 613.1b), which the scenario "CR 613.1b the host's
-- controller is the projected one, not its owner" in data/scenarios/aura
-- proves.
--
-- slotControllers holds a slot's player as themselves (Portal Manipulator's
-- "their opponents").
--
-- A key for every slot the map names, so a slot answered with no target (CR
-- 601.2c's "up to") or one CR 608.2b emptied answers an EMPTY set and
-- ControllerRelatesToBound and Shares CreatureType Bound refuse there, the
-- latter for a slot holding only a player too; only a slot nobody has answered
-- yet is absent, where they widen. slotObjects keeps only the slots naming an
-- object, its own doctrine. Measures only for a slot naming exactly ONE
-- object: no printed comparison asks a group for one. All thunks: a filter
-- naming none of the atoms forces no projection.
framedBySlots :: GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Filter.Context -> Filter.Context
framedBySlots gs recipients context =
  let lastKnown = viewWithLastKnownAnywhere gs
      objects = Binding.objectsOfSlots recipients
      objectsOf = Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList
      over read_ = fmap (foldMap (foldMap read_ . lastKnown) . objectsOf) recipients
      hostController oid = case Game.hostOf oid gs of
        Just host | Set.member host (GameState.battlefield gs) -> maybe Set.empty Set.singleton (View.controllerOf host gs)
        _ -> Set.empty
      oneObject named = case Set.toList named of
        [oid] -> Just oid
        _ -> Nothing
      leftStack oid = fmap LastKnown.zone (Game.lastKnownOf oid gs) == Just Zone.Stack
      measures =
        Map.fromList
          ( do
              (slot, named) <- Map.toList objects
              Just oid <- [oneObject named]
              Just view <- [lastKnown oid]
              (measure, n) <- Map.toList (Filter.measuresOf view)
              pure ((slot, measure), n)
          )
   in context
        { Filter.slotObjects = objects,
          Filter.slotPlayers = Binding.playersBySlot recipients,
          Filter.slotNames = over Filter.names,
          Filter.slotSplicedNames = fmap (foldMap (\oid -> Game.splicedNamesOf oid gs) . objectsOf) recipients,
          Filter.slotControllers = Map.unionWith Set.union (over (maybe Set.empty Set.singleton . Filter.controller)) (Binding.playersBySlot recipients),
          Filter.slotCreatureTypes = fmap (Map.unionsWith Set.union . fmap (\view -> Map.singleton (Filter.controller view) (Set.filter Subtype.isCreatureType (Filter.subtypes view))) . Maybe.mapMaybe lastKnown . Set.toList . objectsOf) recipients,
          Filter.slotCardTypes = over Filter.cardTypes,
          -- CR 608.2h: beside the stack's objects, each stack object a slot
          -- names that has left it, for TargetedBy. The scenario
          -- orvar-the-all-form-copies-the-last-target-of-a-redirected-spell-then-countered
          -- proves it.
          Filter.stackViews = Filter.stackViews context <> Seq.fromList (Maybe.mapMaybe lastKnown (Set.toList (Set.filter leftStack (Set.unions (Map.elems objects))))),
          Filter.slotViews = fmap (Seq.fromList . Maybe.mapMaybe lastKnown . Set.toList . objectsOf) recipients,
          Filter.slotColors = over Filter.colors,
          Filter.slotMeasures = measures,
          Filter.slotHostControllers = fmap (foldMap hostController . objectsOf) recipients,
          -- CR 120.1: by id, as withCharacteristicsOf fills the source's, so a
          -- departed target still answers.
          Filter.slotDealtDamage = fmap (fmap (\oid -> (oid, Count.dealtDamageTo oid gs, Count.dealtDamageEarlier oid gs)) . Set.toList . objectsOf) recipients,
          -- CR 801.11 / 614.12: what the reader sees, as
          -- Resolve.Slots.battlefieldMatching cuts its sweep.
          Filter.battlefieldViews = fmap (viewsOf gs) (Seq.fromList (SourceContext.seenPermanents (\oid -> View.controllerOf oid gs) context gs)),
          -- CR 404.1: every graveyard's cards, the group's own filter naming whose.
          Filter.graveyardViews = fmap (viewsOf gs) (Foldable.fold (GameState.graveyard gs)),
          -- CR 601.2i: every spell cast this turn in range, SourceContext.framedWith's
          -- reading, for a context no source frames.
          Filter.castViews = Count.castViewsThisTurn lastKnown context gs,
          -- CR 508.5's second case, for a source with no attack of its own: an
          -- ability referring to an attacking creature it has bound means that
          -- creature's defending player (Kusari-Gama's damager). Only the one
          -- damager (Binding.combatDamager), which is all the lint "CR 508.5 no
          -- card writes ControlledByRole Defending outside ..." admits; never
          -- the damaged object, which Kusari-Gama asks to be blocking. With the
          -- damager neither attacking nor removed from an attack, CR 506.2's
          -- defending player, the one CR 802.2a's controller chose as the
          -- ability resolved (Parun.Engine.Resolve's chooseDefendingPlayer).
          Filter.defendingPlayers = case Filter.defendingPlayers context of
            [] -> case (\oid -> Defender.defendingPlayerOf viewWithLastKnownAnywhere oid gs) =<< oneObject =<< Map.lookup Binding.combatDamager objects of
              Just one -> [one]
              Nothing -> foldMap Set.toList (Map.lookup Binding.chosenDefendingPlayers (Binding.playersBySlot recipients))
            framed -> framed
        }

-- CR 903.3e: `context` with the creature types of the perspective player's
-- commanders, each read through its projection wherever it is, the command zone
-- and the stack included (Parun.Engine.Commander.commandersOf), less a
-- phased-out one (CR 702.26b):
-- data/scenarios/commander/cr-702-26b-path-of-ancestry-does-not-scry-for-a-phased-out-commander-s-type.json.
framedByCommanders :: GameState.GameState -> Filter.Context -> Filter.Context
framedByCommanders gs context =
  context
    { Filter.commanderCreatureTypes =
        foldMap
          (\pid -> foldMap (Set.filter Subtype.isCreatureType . Filter.subtypes . (\x -> viewOfObject x gs)) (filter (\x -> Map.notMember x (GameState.phasedOut gs)) (Commander.commandersOf pid gs)))
          (Filter.perspective context)
    }

-- Filter.contextFor with a recipient map framed in through framedBySlots, for
-- a caller that holds the map rather than a binding environment: a cost's
-- candidate pools (Parun.Engine.Cost, off the announcement CR 601.2c made before
-- CR 601.2h pays) and a sacrifice criterion
-- (Parun.Engine.Replacement.matchesPermanent).
contextWithSlots :: GameState.GameState -> Maybe PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Filter.Context
contextWithSlots gs perspective source slots =
  framedBySlots gs slots (Filter.contextIn gs perspective source)

-- framedBySlots off a whole binding environment as announced
-- (Binding.recipientsBySlot over its own targets): CR 603.4's intervening "if",
-- which Event.Trigger checks as the trigger is gathered and Stack again at CR
-- 608.2a -- before CR 608.2b's re-check, so no target has been dropped yet.
framedByBindings :: GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Filter.Context
framedByBindings gs bindings = framedBySlots gs (Binding.recipientsBySlot (Binding.targetsOf bindings) bindings)

-- Parun.Engine.SourceContext.sourceContext with the source's projected
-- characteristics filled too (withCharacteristicsOf): THE context a source's
-- own ability is matched in, everywhere outside the CR 613 layer fold. The
-- fold builds its contexts through SourceContext directly, with its own bounded
-- view, since projecting the source from inside its own projection would not
-- terminate.
sourceContext :: GameState.GameState -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context
sourceContext gs perspective source =
  framedBy source gs (Filter.contextIn gs perspective (Just source))

-- sourceContext as the ability of `source` named `reader` reads it: that name
-- (Filter.reader) and the choices, exiles and notes of the acquisition it came
-- with (CR 607.5, Game.acquisitionFor).
sourceContextFor :: Maybe AbilityName.AbilityName -> GameState.GameState -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Context
sourceContextFor reader gs perspective source =
  (framedWith (SourceContext.choicesOf (Game.acquisitionFor reader source gs) source gs) source gs (Filter.contextIn gs perspective (Just source))) {Filter.reader = reader}

-- SourceContext.framedBy through the projection plus withCharacteristicsOf:
-- every source-derived field.
framedBy :: ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
framedBy source gs = framedWith (SourceContext.choicesOf (Game.acquisitionOf source gs) source gs) source gs

-- framedBy with the choices supplied (a stored effect's, CR 608.2h),
-- everything else read off the board.
framedWith :: SourceChoices.SourceChoices -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
framedWith choices source gs =
  withCastBoard source gs
    . withCharacteristicsOf source gs
    . SourceContext.framedWith (viewWithLastKnownAnywhere gs) choices source gs

-- CR 601.2i: `context` reading a Quantity.AsCast off the board `source` became
-- cast on (Snapshots.boardAsCast), as its text now words it (CR 612.1). 0 for
-- an object never cast, a spell copy included (CR 707.10), and for a reader
-- who did not cast it: CR 109.5 makes "you" the spell's controller now, who
-- did not cast it once a control change moved it (Aethersnatch).
-- data/scenarios' Steer Clear cases prove each. CR 400.7d: the permanent the
-- spell became reads it too, Parun.Engine.Event.Carry.recast re-keying the
-- board to it, framed by the spell's id on that board (Orator of Ojutai).
withCastBoard :: ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
withCastBoard source gs context =
  context
    { Filter.asCast = \inner -> case Map.lookup source (Snapshots.boardAsCast (GameState.snapshots gs)) of
        Just (spell, board) | Maybe.isJust (Filter.perspective context), Filter.perspective context == View.controllerOf spell board -> Quantity.evaluate (fullView board) (sourceContext board (Filter.perspective context) spell) board spell inner
        _ -> Just 0
    }

-- CR 601.2i: whether `pc`'s text holds a Quantity.AsCast. As a spell: in its
-- clauses' conditions, effects or modifications (Lethal Exploit's -1/-1 each)
-- or in its CR 113.6g can't-be-countered condition (Dragonlord's Prerogative).
-- As the permanent it becomes (CR 400.7d): in its triggered abilities' and
-- printed replacements' conditions and effects (Orator of Ojutai's intervening
-- if, Scaleguard Sentinels' entry counter). Parun.Engine.Cast.fileCastBoard
-- and Parun.Engine.Event.Carry.forgetCastBoard decide on it.
readsCastBoard :: PC.ProjectedCharacteristics -> (Bool, Bool)
readsCastBoard pc =
  let clausesOf modal = foldMap (Foldable.toList . Mode.clauses) (Modal.modes modal) <> Foldable.toList (Modal.shared modal)
      inClauses = foldMap (\clause -> foldMap inCondition (Clause.condition clause) <> foldMap inEffect (Clause.effects clause)) . clausesOf
      inAbility =
        Children.abilityLeaves
          { Children.abilityQuantity = Const.Const . inQuantity,
            Children.abilityCondition = Const.Const . inCondition,
            Children.abilityModal = Const.Const . inClauses,
            Children.abilityReplacement = Const.Const . Const.getConst . Children.replacementEffectChildren inReplacement
          }
      inReplacement =
        Children.replacementLeaves
          { Children.replacementQuantity = Const.Const . inQuantity,
            Children.replacementCondition = Const.Const . inCondition,
            Children.replacementEffect = Const.Const . inEffect
          }
      inQuantity q =
        let own = case q of
              Quantity.Type.AsCast _ -> Monoid.Any True
              _ -> Monoid.Any False
         in own <> Const.getConst (Children.quantityChildren (Children.descendingQuantities (Const.Const . inQuantity)) q)
      inCondition = Const.getConst . Children.conditionChildren Children.conditionLeaves {Children.conditionQuantity = Const.Const . inQuantity, Children.conditionNested = Const.Const . inCondition}
      inEffect = Const.getConst . Children.effectChildren Children.effectLeaves {Children.onQuantity = Const.Const . inQuantity, Children.onCondition = Const.Const . inCondition, Children.onModification = Const.Const . inModification, Children.onEffect = Const.Const . inEffect}
      inModification = Const.getConst . Children.modificationChildren Children.modificationLeaves {Children.modificationQuantity = Const.Const . inQuantity}
      uncounterable = case PC.counterability pc of
        Counterability.CantBeCountered condition -> foldMap inCondition condition
        Counterability.Counterable -> mempty
      onPermanent =
        foldMap (Const.getConst . Children.triggeredAbilityChildren inAbility) (PC.triggeredAbilities pc)
          <> foldMap (Const.getConst . Children.printedReplacementChildren inAbility) (PC.replacementEffects pc)
   in (Monoid.getAny (inClauses (PC.spell pc) <> uncounterable), Monoid.getAny onPermanent)

-- `context` with `object`'s projected power, toughness, mana value, colours and
-- names, and its counters, as the source's (CR 613), through its last known
-- information once it has left (viewWithLastKnownAnywhere): CR 608.2b's
-- re-check and CR 608.2h's effects alike: the fields the source-comparison
-- atoms read (Filter.Measures' OfSource and OfSourceCounters operands and
-- Filter.Shares Source's colours, names, sectors, creature types and attacked
-- player or planeswalker).
-- Leaves every other field alone, so CR 509.1b's pairwise restrictions, framed
-- by the creature being compared rather than by an ability's source, take these
-- and not its choices.
--
-- All thunks over one view: a filter naming none of the atoms projects
-- nothing. pairwiseContext is the CR 509.1b framing.
withCharacteristicsOf :: ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
withCharacteristicsOf object gs = withCharacteristicsFrom (viewWithLastKnownAnywhere gs object) object gs

-- withCharacteristicsOf off a view the caller already holds: a trigger event's
-- board sample (CR 603.10), Parun.Engine.Event.Binding.counterpartContext.
withCharacteristicsFrom :: Maybe Filter.View -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
withCharacteristicsFrom view object gs context =
  context
    { Filter.sourceMeasures = sourceMeasuresOf view,
      Filter.sourceCounters = Filter.counters <$> view,
      Filter.sourceColors = foldMap Filter.colors view,
      Filter.sourceSectors = foldMap (Sector.sectorsIn . Filter.designations) view,
      Filter.sourceNames = foldMap Filter.names view,
      Filter.sourceCreatureTypes = foldMap (Set.filter Subtype.isCreatureType . Filter.subtypes) view,
      Filter.sourceAttacked = foldMap Filter.attackTargets view,
      Filter.sourceDealtDamage = Count.dealtDamageTo object gs,
      Filter.sourceDealtDamageEarlier = Count.dealtDamageEarlier object gs,
      Filter.sourceActedOn = Count.actedOnThisTurn object gs,
      Filter.sourceBefore = Count.departedAs gs object,
      Filter.sourceBlocked = foldMap Filter.blocked view,
      Filter.sourceBandmates = foldMap Filter.bandmates view
    }

-- The source's measures a Filter.Measures OfSource operand reads, off its
-- view: withCharacteristicsOf's and affectedContext's one reading.
sourceMeasuresOf :: Maybe Filter.View -> Map.Map Measure.Measure Integer
sourceMeasuresOf = foldMap (\v -> Map.union (Filter.measuresOf v) (Map.fromList [(Measure.Power, 0), (Measure.Toughness, 0), (Measure.TotalPowerAndToughness, 0)]))

-- CR 509.1b: the context a pairwise blocking restriction or cost is matched
-- in, framed by the creature being compared (Spitfire Handler's "this
-- creature", Ironclaw Curse's blocker) rather than by the restriction's
-- source: its controller and its projected characteristics, and none of the
-- source's choices.
pairwiseContext :: GameState.GameState -> ObjectId.ObjectId -> Filter.Context
pairwiseContext gs creature =
  withCharacteristicsOf creature gs (Filter.contextIn gs (View.controllerOf creature gs) (Just creature))

-- CR 603.10's first sentence: a permanent as a trigger event's own board sample
-- (Event.Trigger.battlefieldAt) shows it -- the characteristics, controller,
-- attachers and counters it had immediately after the event -- whether it still
-- stands or has since left, in which case CR 608.2h's record supplies what the
-- sample does not carry. The attachers come off the same `board`, so an Aura CR 704.5m has
-- buried since still enchants it; data/scenarios's
-- venom-fires-though-the-block-toll-knocks-it-off-its-host proves it.
--
-- Its standing in combat comes off `atEvent`, the whole game the event left
-- (Event.Match.gameAfter), since Combat.removeChanged runs before the scan;
-- data/scenarios's
-- coveted-jewel-changes-hands-though-the-unblocked-attacker-returns-to-its-owner
-- proves it. So does its pairing, since Soulbond.endWhenBroken runs before the
-- scan too; data/scenarios's
-- donna-noble-hits-for-the-lethal-damage-its-partner-took proves it.
sampledView :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> ObjectId.ObjectId -> BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics -> GameState.GameState -> Filter.View
sampledView board atEvent oid candidate gs =
  let pc = BattlefieldCandidate.characteristics candidate
      controller = BattlefieldCandidate.controller candidate
      counters = BattlefieldCandidate.counters candidate
      attacher aid = maybe (viewWithLastKnownAnywhere gs aid) (\c -> Just (sampledView board atEvent aid c gs)) (Map.lookup aid board)
      view = case Game.lastKnownOf oid gs of
        Just lk -> Count.lastKnownView (viewWithLastKnownAnywhere gs) oid gs lk {LastKnown.characteristics = pc, LastKnown.controller = controller, LastKnown.counters = counters}
        Nothing -> View.viewOfCharacteristics (viewWithLastKnownAnywhere gs) oid pc (Just controller) counters gs
   in standingAt atEvent oid view {Filter.attachedViews = Maybe.mapMaybe attacher (Set.toList (BattlefieldCandidate.attached candidate))}

-- CR 603.10 / 506.4 / 702.95e: `view` with its standing in combat and its
-- pairing read off `atEvent`, for a permanent on that game's battlefield. Each
-- field is lazy, so a filter asking none of them projects nothing.
standingAt :: GameState.GameState -> ObjectId.ObjectId -> Filter.View -> Filter.View
standingAt atEvent oid view
  | Set.member oid (GameState.battlefield atEvent) =
      let stood = viewOfObject oid atEvent
       in view
            { Filter.attacking = Filter.attacking stood,
              Filter.attackingAlone = Filter.attackingAlone stood,
              Filter.attackingPlayer = Filter.attackingPlayer stood,
              Filter.attackingPlaneswalker = Filter.attackingPlaneswalker stood,
              Filter.attackingBattle = Filter.attackingBattle stood,
              Filter.blocking = Filter.blocking stood,
              Filter.blockingAlone = Filter.blockingAlone stood,
              Filter.blockStatus = Filter.blockStatus stood,
              Filter.blockers = Filter.blockers stood,
              Filter.blocked = Filter.blocked stood,
              Filter.bandmates = Filter.bandmates stood,
              Filter.blockedViews = Filter.blockedViews stood,
              Filter.paired = Filter.paired stood
            }
  | otherwise = view

-- CR 110.2's controller off viewWithLastKnownAnywhere (CR 608.2h): controllerOf
-- for an object that exists, the record's for one that has left, Nothing for an id
-- naming neither. CR 702.15b is why a departed source's controller is wanted.
controllerWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerWithLastKnown oid gs = Filter.controller =<< viewWithLastKnownAnywhere gs oid

-- CR 608.2h: controllerWithLastKnown as an effect of `source` reads it. A card
-- with no controller (CR 108.4) that an effect of `source` made out of a
-- permanent or spell answers with who last controlled that: Winds of Abandon's
-- "for each creature exiled this way, its controller", whose slot names the
-- arrivals. A card anything else moved is a new object (CR 400.7) and keeps CR
-- 108.4a's owner, however recently it moved. The scenarios
-- martyrs-cry-draws-for-the-player-who-controlled-a-stolen-creature,
-- winds-of-abandon-overloaded-* and
-- retether-orders-an-aura-another-player-last-controlled-with-your-others prove
-- it.
--
-- By source rather than by resolution, since a delayed or reflexive ability
-- shares its creator's (CR 603.7d, 603.12).
controllerAsMoved :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerAsMoved source oid gs =
  let uncontrolled = maybe False (not . Count.heldByController . Object.zone) (Game.lookupObject oid gs)
      departed = do
        Monad.guard uncontrolled
        moved <- Count.arrivingMove gs oid
        Monad.guard (fmap Cause.source (Moved.causedBy moved) == Just source)
        record <- Game.lastKnownOf (ZoneChange.departed (Moved.change moved)) gs
        Monad.guard (Count.heldByController (LastKnown.zone record))
        Just (LastKnown.controller record)
   in Foldable.asum [departed, controllerWithLastKnown oid gs]

-- `project` with CR 608.2h's fallback, for a reader that wants what the view does
-- not carry: keyword COUNTS (CR 702.164b's toxic total, Event.damageEvent),
-- delayed-trigger text, or the whole fold of a gone object: CR 603.3b's "the
-- final chapter ability of a Saga you control" needs both the subtype and the
-- chapter abilities of a Saga that may have left the battlefield before CR 117.5
-- gathered the trigger, and CR 608.2h is the authority for answering at all. The
-- record holds the projection taken as the object ceased, so a Saga that was a
-- COPY of another card answers with the copy's chapters rather than the printed
-- card's. Proved by
-- data/scenarios/trigger/cr-608-2h-the-watcher-reads-the-dead-saga-s-last-known-information.json
-- and
-- data/scenarios/trigger/cr-707-2-a-copy-of-the-saga-answers-with-the-copy-s-chapters.json.
--
-- `pcs` is a board the caller already projected (projectGiven); Map.empty
-- projects afresh.
projectWithLastKnown :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectWithLastKnown pcs oid gs = case Game.lastKnownOf oid gs of
  Just lk -> LastKnown.characteristics lk
  Nothing -> projectGiven pcs oid gs

-- CR 608.2h: projectWithLastKnown for an object lending its abilities, less
-- the activated ones whose "as long as" grant did not function where a
-- departed one last existed (CR 113.6) or had lapsed there, as
-- Count.snapshotRoster has it. The scenario
-- havengul-lich-gains-no-ability-villainous-ogre-lacked-in-the-graveyard proves
-- the zone; the lapse is CR 611.3a's, which no scenario tells apart here.
lenderWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
lenderWithLastKnown oid gs = case Game.lastKnownOf oid gs of
  Just lk ->
    let pc = LastKnown.characteristics lk
        had a = AbilityZone.grantFunctionsIn (LastKnown.home lk) (PC.delayedAbilities pc) (LastKnown.zone lk) a && Count.grantHeld (LastKnown.lapsedGrants lk) a
     in pc {PC.activatedAbilities = filter had (PC.activatedAbilities pc)}
  Nothing -> project oid gs

-- CR 603.7 / 707.2: the text an Effect.ArmDelayedTrigger's or a
-- Parun.Types.WhenSpent's NAME stands for on `source` -- its rules text as
-- projected (PC.delayedAbilities), so a copy, a merged permanent (CR 702.140e)
-- and a conjured duplicate arm the text they carry rather than their printed
-- card's, and a departed source answers with its last known text (CR 608.2h).
-- Then the printed card's other faces (Game.declaredDelayedAbility), for the
-- face that turned away mid-resolution.
--
-- An ability object reads the declarations it froze instead
-- (armedDelayedAbility), so this answers a spell's own text and a mana
-- ability's WhenSpent. A regression fence for both: no board in the suite has a
-- spell or a mana source whose projected declarations differ from its printed
-- card's. The merged half is one too, the printed fallback walking every
-- component as well.
declaredDelayedAbility :: ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
declaredDelayedAbility source name gs =
  Foldable.asum [Map.lookup name (PC.delayedAbilities (projectWithLastKnown Map.empty source gs)), Game.declaredDelayedAbility source name gs]

-- CR 113.7a: the declarations an ability freezes as it is activated or
-- triggers -- its source's projected ones (CR 707.2), with the source's last
-- known text for a source already gone. data/scenarios/copy's Baboon Spirit
-- and Mirrorweave scenario proves an activated ability's.
delayedSnapshotOf :: ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
delayedSnapshotOf source gs = PC.delayedAbilities (projectWithLastKnown Map.empty source gs)

-- CR 603.7: the text an Effect.ArmDelayedTrigger stands for as `resolving`
-- resolves -- the one it carries (Game.carriedDelayedAbility), else its name in
-- the declarations an ability object froze on the stack (CR 113.7a), else its
-- name on the source (declaredDelayedAbility), which is a spell's own text.
-- data/scenarios/copy's Baboon Spirit and Mirrorweave scenario proves the
-- frozen half.
armedDelayedAbility :: ObjectId.ObjectId -> ObjectId.ObjectId -> ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility Card.Type.Card) -> GameState.GameState -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
armedDelayedAbility resolving source arm gs =
  let name = ArmDelayedTrigger.name arm
      -- CR 613.1f: an ability acquired from a lending card means that card's
      -- declaration of the name (Binding.delayedAsRead). A mana ability has
      -- no object to name it (CR 605.3b), so its arms carry theirs
      -- (carryingDelayed).
      frozen = frozenDelayed resolving gs >>= \(reader, delayed) -> Map.lookup name (Binding.delayedAsRead reader delayed)
   in Foldable.asum [Game.carriedDelayedAbility arm, frozen, declaredDelayedAbility source name gs]

-- CR 113.7a / 613.1f: `effect` with each delayed ability it arms by name
-- carried instead (Game.carriedDelayedAbility): the one the name means to
-- the ability named `reader` among `delayed` (Binding.delayedAsRead). For an
-- ability CR 605.3b gives no object to freeze its declarations on
-- (frozenDelayed), and one whose text outlives the declarations it read. A name
-- `delayed` misses is left to armedDelayedAbility's fallbacks.
carryingDelayed :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
carryingDelayed reader delayed =
  let declared = Binding.delayedAsRead reader delayed
      carry effect = case effect of
        Effect.ArmDelayedTrigger arm
          | Maybe.isNothing (ArmDelayedTrigger.ability arm),
            Just ability <- Map.lookup (ArmDelayedTrigger.name arm) declared ->
              Effect.ArmDelayedTrigger arm {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered ability)}
        _ -> Identity.runIdentity (Children.effectChildren Children.effectLeaves {Children.onEffect = Identity.Identity . carry} effect)
   in carry

-- CR 113.7a: the name of an ability object and the declarations it froze as it
-- was activated or triggered; Nothing for a spell, which froze none.
frozenDelayed :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Maybe AbilityName.AbilityName, Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)))
frozenDelayed resolving gs = case fmap Object.source (Game.lookupObject resolving gs) of
  Just (Source.OfAbility activated) -> Just (ActivatedAbility.name (ActivatedAbilitySource.ability activated), ActivatedAbilitySource.delayed activated)
  Just (Source.OfTrigger triggered) -> Just (TriggeredAbility.name (TriggeredAbilitySource.ability triggered), TriggeredAbilitySource.delayed triggered)
  _ -> Nothing

-- CR 603.7 / 113.7a: the declarations a delayed ability `resolving` creates
-- can arm in its turn (DelayedTrigger.delayed) -- the ones `resolving` itself
-- reads, an ability object's frozen and a spell's its own text. So a delayed
-- ability an acquired ability armed still arms the lending card's second
-- after its holder has lost the first, which
-- data/scenarios/koh-the-face-stealer-s-borrowed-delayed-trigger-outlives-the-choice.json
-- proves.
delayedReadBy :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
delayedReadBy resolving source gs = maybe (delayedSnapshotOf source gs) snd (frozenDelayed resolving gs)

-- The ViewOf a count gets when it is evaluated while `bound` is being applied:
-- candidates projected through the layers BEFORE that one. EVERY object in the
-- game, in whatever zone -- CR 613.1 names no zone. WHICH effects reach it is the
-- affected set's question, and four of the six arms reach off the battlefield:
-- Affected.TheseObjects (a fixed id set, CR 611.2c), MatchingAnywhere,
-- MatchingOffBattlefield, and Attached, which reads the SOURCE's host and so
-- carries no gate of its own. Only Matching and AttachedPlayerControls spell out
-- a battlefield conjunct.
--
-- Nothing for an id that names no object: CR 400.7 makes a departed object a new
-- one, and a caller handed a dead id wants the no-op an unevaluable quantity
-- already gives. fullView answers Just there, which is why
-- viewWithLastKnownAnywhere has to guard it. CR 701.3a: an attached candidate's
-- HOST is read at this same bound, and so are the permanents attached TO it,
-- which keeps a Filter.AttachedTo or Filter.HasAttached reached from inside the
-- fold out of a loop.
--
-- CR 208.5's substituted 0 rides along through noValueAt, which is what makes
-- this reader agree with the finished fold's projectFrom, and with
-- projectDeciding's running board, about a creature whose only source of a P/T
-- value was stripped. That call is a REGRESSION FENCE and not a proven
-- behaviour: mutating it away left the suite green (2026-08-27), no board in
-- data/cards reaching a no-value creature through this reader rather than
-- through the running board, where Parun.PowerToughnessSpec's Synthetic Withering
-- Comparison case proves it.
viewUpTo :: Layer.Layer -> [Gathered] -> GameState.GameState -> Count.ViewOf
viewUpTo bound cands gs = viewUpToGiven (View.controlGrants gs) bound cands gs

-- viewUpTo with the grant list PRECOMPUTED, which the layer fold holds once per
-- object rather than once per peer this reader is asked about.
viewUpToGiven :: [View.ControlGrant] -> Layer.Layer -> [Gathered] -> GameState.GameState -> Count.ViewOf
viewUpToGiven grants bound = viewAdmitting grants (< bound)

-- viewUpToGiven over the layers `admits` names: conditionHolds reads through
-- its own layer rather than up to it.
viewAdmitting :: [View.ControlGrant] -> (Layer.Layer -> Bool) -> [Gathered] -> GameState.GameState -> Count.ViewOf
viewAdmitting grants admits cands gs =
  let -- Bound before `oid`, so the candidate-only work is shared by every
      -- object this view is asked about, peers included, and so is `grants`.
      forObject = projectDecidingFrom (const grants) noncreaturePT View.copiableCharacteristics admits cands
      viewOf oid =
        if Map.member oid (GameState.objects gs)
          then Just (View.viewOfCharacteristics viewOf oid (noValueWhere admits (fst (forObject oid gs))) (View.controllerOfGiven grants oid gs) (View.countersOf oid gs) gs)
          else Nothing
   in viewOf

-- CR 707.2a: the replacement effects this object's copiable rules text gives it,
-- staticAbilitiesOf's sibling for the ability kind CR 614 asks about, written
-- the same way for the same two reasons.
copiableReplacementsOf :: ObjectId.ObjectId -> GameState.GameState -> [PrintedReplacement.PrintedReplacement Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
copiableReplacementsOf oid gs = case View.copiableOrFaceOf oid gs of
  Right snapshot -> PC.replacementEffects snapshot
  Left printed -> foldMap Face.replacementEffects printed

-- CR 707.2a: does any keyword this object's copiable rules text gives it satisfy
-- `p`? The third of staticAbilitiesOf's shape, and a PREDICATE rather than a
-- container because the two arms carry different ones -- a snapshot counts each
-- keyword (CR 613 layer 6 gives multiplicity) where a face only lists them.
anyCopiableKeyword :: (Keyword.Type.Keyword -> Bool) -> ObjectId.ObjectId -> GameState.GameState -> Bool
anyCopiableKeyword p oid gs = case View.copiableOrFaceOf oid gs of
  Right snapshot -> Foldable.any p (Map.keys (PC.keywords snapshot))
  Left printed -> Foldable.any (Foldable.any p . Face.keywordSet) printed

-- CR 707.2: does this object's copiable rules text give it a card type or subtype
-- that intrinsicReplacementsOf mints a CR 614.1c entry row from -- CR 306.5b's
-- planeswalker, CR 310.4b's battle or CR 715.3a's Saga? The fourth of
-- staticAbilitiesOf's shape, and a PREDICATE for anyCopiableKeyword's reason: the
-- two arms hold different containers, a projection's two type sets against a
-- face's one type line.
--
-- CARD TYPE and SUBTYPE are copiable, which rule 707.2 says outright, so a
-- permanent that entered as or became a copy of one of the three answers off what
-- it copied. What is NOT read here is the layer-4 result: a subtype a static
-- ability writes reaches the same rows through grantsMintingType, asked of the
-- GRANTOR, because an affected set is unknown without the projection this gate
-- exists to skip.
copiableMintsType :: ObjectId.ObjectId -> GameState.GameState -> Bool
copiableMintsType oid gs =
  let fromFace face =
        Foldable.elem Subtype.Type.Saga (TypeLine.subtypes (Face.typeLine face))
          || Foldable.any mintingCardType (TypeLine.types (Face.typeLine face))
   in case View.copiableOrFaceOf oid gs of
        Right snapshot -> Set.member Subtype.Type.Saga (PC.subtypes snapshot) || Foldable.any mintingCardType (PC.cardTypes snapshot)
        Left printed -> Foldable.any fromFace printed

-- CR 613.3 / 613.1e: the object's own colour-defining ability, applied at the
-- start of layer 5. Folded in place rather than gathered: a CDA affects only its
-- own object (CR 604.3a(3)) and has no timestamp to sort on. Read off the partial
-- projection's keywords, which at layer 5 hold exactly CR 604.3a(2)'s sources. A
-- GRANTED devoid never reaches here -- CR 604.3a denies it CDA status, so
-- grantedDefiningParts routes it into layer 5 as a timestamped colour effect.
-- An object that lost its ability in layer 3 or 4 (CR 612.5, 305.7) is left its
-- underlying colours. The scenarios
-- cr-612-5-transguild-courier-s-all-colors-moves-to-the-bears and
-- blood-moon-takes-all-colors-from-an-ashaya-made-transguild-courier prove it.
--
-- CR 607.2p's chosen colour is added here rather than in the copiable
-- values: the ability is copiable, the choice is the commander's alone
-- (Commander.chosenColorOf), so a copy is no colour by it (CR 607.5a).
applyColorDefining :: GameState.GameState -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applyColorDefining gs oid pc
  | View.definesColorless (Map.keysSet (PC.keywords pc)) = pc {PC.colors = Set.empty}
  | otherwise = pc {PC.colors = View.definedColorsOr (Commander.chosenColorOf oid gs) (PC.underlyingColors pc) (PC.characteristicColors pc)}

-- CR 613.3 / 613.1d: the object's own subtype-defining ability, CR 702.73a's
-- changeling, at the start of layer 4 -- applyColorDefining one layer down, and
-- every reason in its header carries over. A UNION, since CR 205.1b keeps the
-- subtypes of the object's other families. Being at the START of layer 4 is what
-- makes Turn to Frog's CreatureSubtype Replace win over it. CR 205.3d gates it like
-- any other grant, which on a printed changeling object refuses nothing:
-- every printed changeling is a creature or Kindred card, and both correlate
-- with CR 205.3m's list. Judged against the object's OWN card types rather than
-- any unit's: a CDA is an effect of its own (CR 613.3), not a part of one of the
-- modification units applyUnit folds.
applySubtypeDefining :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applySubtypeDefining pc =
  if View.definesEveryCreatureType (Map.keysSet (PC.keywords pc))
    then pc {PC.subtypes = Set.union (gainableSubtypes (PC.cardTypes pc) Subtype.everyCreatureType) (PC.subtypes pc)}
    else pc

-- The ViewOf that reads every object at its BASE characteristics, for a caller
-- feeding the projection rather than reading it. fullView and viewUpTo are the
-- counterparts. Nothing for an id naming no object. Parun.ProjectionSpec's
-- Synthetic Entwined Grove pair proves the bound: read through fullView, an
-- Aura's host re-enters the gather and the case never finishes.
baseView :: GameState.GameState -> Count.ViewOf
baseView gs oid =
  if Map.member oid (GameState.objects gs)
    then Just (View.viewOfCharacteristics (baseView gs) oid (View.copiableCharacteristics oid gs) (View.controllerOf oid gs) (View.countersOf oid gs) gs)
    else Nothing

-- CR 608.2h / 611.2d: evaluate a modification's quantities once and rewrite them
-- to literals, when Resolve stores a continuous effect.
--
-- TWO objects, neither of them the affected one. `source` is CR 113.7a's source;
-- `announcedOn` is the object CR 601.2b stamped the chosen X on -- for an
-- ACTIVATED ability the ability object, not the permanent. An affected object is
-- reached only through a slot the context binds (Parun.Types.ModifyTarget's
-- `each`).
--
-- Not applied to a static ability's effect (CR 611.2 scopes 611.2a-d to a
-- resolution, and CR 611.3a's effect is regenerated per projection), nor to
-- what frozenStaticParts hands over as a permanent leaves. Nothing when a
-- quantity cannot be evaluated at store time: it cannot be determined later
-- either.
--
-- The VIEW comes from the caller too, so the resolution's CR 608.2h reader
-- (Parun.Engine.Resolve.Slots.effectViewOf) answers for an object that has left:
-- Gyox, Brutal Carnivora's "+X/+X, where X is the number of oil counters on it"
-- reads a creature that died, and the scenario in data/scenarios/conjure proves
-- it.
--
-- The CONTEXT comes from the caller rather than being built here, because a
-- Filter.contextFor built here would carry no slot bindings: Quantity.AgainstSlot
-- reads Filter.slotObjects, so against an empty map it answers Nothing, the
-- freeze answers Nothing, and Resolve stores no continuous effect at all. Rush of
-- Blood's "+X/+0 ... where X is its power" is one producer; Paladin Class's
-- level-3 "+1/+1 for each other attacking creature" is another, whose Count
-- filter reads the same map through Filter.IsBound. Parun.Engine.Resolve.Slots.effectContext
-- is the one engine caller's spelling.
freezeQuantities :: Count.ViewOf -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Filter.Context -> Modification.Modification ability -> Maybe (Modification.Modification ability)
freezeQuantities viewOf gs announcedOn source context m =
  let freeze q = fmap Quantity.Type.Literal (Quantity.evaluateFor viewOf context gs announcedOn source q)
   in case m of
        Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) -> fmap Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness <$> traverse freeze p <*> traverse freeze t)
        Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) -> fmap Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness <$> freeze p <*> freeze t)
        -- CR 608.2h: the colour the source chose as this resolves is locked
        -- into a "protection from the chosen color" grant, ChosenColor's reason
        -- below -- the spell is in a graveyard by the time the grant is
        -- projected (Stave Off). data/scenarios/'s Stave Off scenario proves it.
        --
        -- CR 702.14a: "landwalk of the chosen type" is locked in likewise.
        --
        -- CR 702.16i / 109.5: "each of your opponents" is locked in likewise,
        -- as the players relating thus to the resolving ability's controller,
        -- the context's perspective (Figure of Fable). CR 702.16k: "that
        -- player" is locked in as the one player its slot names (Eon Frolicker).
        -- CR 702.16a: "each of that spell's colors" is locked in as the colours
        -- its slot's object has (Opal Titan).
        Modification.GainKeyword k ->
          let related relation = do
                you <- Foldable.toList (Filter.perspective context)
                q <- Game.stillPlaying gs
                Monad.guard (PlayerRelation.holds (Filter.teams context) relation you q)
                pure q
              bound slot = Filter.soleInSlot Filter.slotPlayers slot context
              acquisition = Game.readingAcquisition announcedOn source gs source
              chosen = Maybe.fromMaybe Set.empty (Game.choiceWithLastKnown Chosen.Colors acquisition source gs)
              shared trait anchor = fmap (\slot -> fmap Filter.Type.HasColor (Set.toList (Map.findWithDefault Set.empty slot (Filter.slotColors context)))) (Keyword.boundColorSlot trait anchor)
           in Just (Modification.GainKeyword (Keyword.withBoundQualities related bound shared (Keyword.withChoices chosen (Game.choiceWithLastKnown Chosen.Colorless acquisition source gs) (Game.choiceWithLastKnown Chosen.Subtype acquisition source gs) (Game.choiceWithLastKnown Chosen.CardType acquisition source gs) (NonEmpty.last <$> Game.choiceWithLastKnown Chosen.Number acquisition source gs) (Game.firstChosenPlayer =<< Game.choiceWithLastKnown Chosen.Players acquisition source gs) k)))
        -- Its cost is derived at projection time, not evaluated from a Quantity,
        -- so there is nothing here to freeze.
        Modification.GainKeywordAtManaCost _ -> Just m
        Modification.GainEnchant _ -> Just m
        Modification.LoseEnchant _ -> Just m
        Modification.GainCastingPermission _ -> Just m
        -- The granted ability's own quantities are NOT frozen: CR 611.2d fixes a
        -- variable in this effect, not in a quoted ability's own future one.
        Modification.GainAbility _ -> Just m
        Modification.GainAbilitiesOfSource _ -> Just m
        Modification.GainKeywordsAmong {} -> Just m
        Modification.GainCardAbilities _ -> Just m
        Modification.GainLentKeyword _ -> Just m
        Modification.GainAbilitiesOfStickers _ -> Just m
        Modification.LoseAllAbilities _ -> Just m
        Modification.LoseNamedAbility _ -> Just m
        Modification.LoseKeyword _ -> Just m
        Modification.LoseKeywordFamily _ -> Just m
        Modification.CantHaveKeyword _ -> Just m
        Modification.LandSubtype {} -> Just m
        -- CR 608.2h: the type the source holds as this resolves is locked in, so
        -- the source's next choice (Effect.ChooseQuality) reaches no
        -- effect already stored. Nothing for a source that chose none. Proved
        -- by data/scenarios/'s Mystic Compass scenario, which Disenchants the
        -- Compass after it resolves.
        Modification.ChosenSubtype ordinal mode family ->
          chosenSubtypeAs mode family . ChosenSubtype.subtype <$> (ChoiceOrdinal.chosenAt ordinal =<< Game.choiceWithLastKnown Chosen.Subtype (Game.readingAcquisition announcedOn source gs source) source gs)
        Modification.CreatureSubtype {} -> Just m
        Modification.AddEverySubtype _ -> Just m
        Modification.LoseEverySubtype _ -> Just m
        -- Nothing frozen: no resolution stores this arm, and the card it reads is
        -- re-picked at every projection (CR 611.3a).
        Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> Just m
        Modification.Subtype {} -> Just m
        Modification.RemoveSubtype _ -> Just m
        Modification.CardType {} -> Just m
        Modification.LoseCardType _ -> Just m
        Modification.AddSupertype _ -> Just m
        Modification.RemoveSupertype _ -> Just m
        Modification.ChangeWord {} -> Just m
        -- Nothing frozen: no resolution stores this arm.
        Modification.ChosenColorWord -> Just m
        Modification.SetController _ -> Just m
        Modification.SetControllerToSource _ -> Just m
        Modification.Colors {} -> Just m
        -- CR 608.2h: the colour the source holds as this resolves is locked
        -- in, ChosenSubtype's reason. Proved by data/scenarios/'s
        -- Distorting Lens scenario, whose second activation recolours another
        -- permanent; the InAddition arm is a regression fence, no resolution in
        -- data/cards/ storing it.
        Modification.ChosenColor mode ->
          Modification.Colors ColorScope.AsCharacteristic mode
            <$> Game.choiceWithLastKnown Chosen.Colors (Game.readingAcquisition announcedOn source gs source) source gs
        Modification.SwitchPowerToughness -> Just m
        -- Payload-free: the two sides are object ids, not quantities.
        Modification.ExchangeTextBoxes -> Just m
        -- The filter is judged against card faces, not quantities.
        Modification.AddNamesMatching _ -> Just m
        -- Nothing frozen: no resolution stores a chosen name.
        Modification.SetName _ -> Just m
        Modification.InsertNameWords _ -> Just m
        -- The extra text's own quantities are its own, GainAbility's reason.
        Modification.HasFullText _ -> Just m
        -- No quantity to freeze: two bare markers.
        Modification.AssignCombatDamage _ -> Just m
        Modification.GrantsController _ -> Just m
        Modification.TapsCounting {} -> Just m
        -- An enum payload, so no quantity either.
        Modification.AssignCombatDamageAs {} -> Just m
        Modification.Intensify n -> fmap Modification.Intensify (freeze n)
        Modification.LoyaltyIsToughness -> Just m
        Modification.NotesExiled -> Just m
        Modification.LethalDamage _ -> Just m
        -- CR 701.15b / 608.2h: the goader is the resolving ability's
        -- controller, the context's perspective, fixed now so a goad
        -- outliving its source keeps it.
        -- data/scenarios/goad/balefang-the-unslayable-token-stays-goaded-by-bob-after-balefang-dies.json
        -- proves it.
        Modification.Goaded goader -> Just (Modification.Goaded (Foldable.asum [goader, Filter.perspective context]))

-- Every Quantity a modification carries, in order. A new Quantity field goes here
-- as well as in freezeQuantities -- the compiler forces the arm, not its content.
quantitiesOf :: Modification.Modification ability -> [Quantity.Type.Quantity]
quantitiesOf m = case m of
  Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) -> Maybe.maybeToList p <> Maybe.maybeToList t
  Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) -> [p, t]
  Modification.GainKeyword _ -> []
  Modification.GainKeywordAtManaCost _ -> []
  -- A target slot's Filter can nest a Count, but a Filter's quantities are read
  -- where the Filter is matched rather than frozen here -- the answer GainKeyword
  -- gives above, whose keyword can nest one too.
  Modification.GainEnchant _ -> []
  Modification.LoseEnchant _ -> []
  Modification.GainCastingPermission _ -> []
  -- The layer fold evaluates nothing inside a quoted ability.
  Modification.GainAbility _ -> []
  Modification.GainAbilitiesOfSource _ -> []
  Modification.GainKeywordsAmong {} -> []
  Modification.GainCardAbilities _ -> []
  Modification.GainLentKeyword _ -> []
  Modification.GainAbilitiesOfStickers _ -> []
  Modification.LoseAllAbilities _ -> []
  Modification.LoseNamedAbility _ -> []
  Modification.LoseKeyword _ -> []
  -- Carries a KeywordFamily, which is payload-free and nests nothing at all.
  Modification.LoseKeywordFamily _ -> []
  Modification.CantHaveKeyword _ -> []
  Modification.LandSubtype {} -> []
  Modification.ChosenSubtype {} -> []
  Modification.CreatureSubtype {} -> []
  Modification.AddEverySubtype _ -> []
  Modification.LoseEverySubtype _ -> []
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> []
  Modification.Subtype {} -> []
  Modification.RemoveSubtype _ -> []
  Modification.CardType {} -> []
  Modification.LoseCardType _ -> []
  Modification.AddSupertype _ -> []
  Modification.RemoveSupertype _ -> []
  Modification.ChangeWord {} -> []
  Modification.ChosenColorWord -> []
  Modification.SetController _ -> []
  Modification.SetControllerToSource _ -> []
  Modification.Colors {} -> []
  Modification.ChosenColor _ -> []
  Modification.SwitchPowerToughness -> []
  Modification.ExchangeTextBoxes -> []
  Modification.AddNamesMatching _ -> []
  Modification.SetName _ -> []
  Modification.InsertNameWords _ -> []
  Modification.HasFullText _ -> []
  Modification.AssignCombatDamage _ -> []
  Modification.GrantsController _ -> []
  Modification.TapsCounting {} -> []
  Modification.AssignCombatDamageAs {} -> []
  Modification.Intensify n -> [n]
  Modification.LoyaltyIsToughness -> []
  Modification.NotesExiled -> []
  Modification.LethalDamage _ -> []
  Modification.Goaded _ -> []

-- CR 612.7 / 108.1: the filter over the Oracle card reference this modification
-- grants the names of, which the projection cannot ask the interpreter about
-- itself. Total, like removesAbilities: a new modification that reads the
-- reference must break this build rather than silently answer Nothing.
referenceQuery :: Modification.Modification ability -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
referenceQuery m = case m of
  Modification.AddNamesMatching f -> Just f
  Modification.SetName _ -> Nothing
  Modification.InsertNameWords _ -> Nothing
  Modification.HasFullText _ -> Nothing
  Modification.SetBasePowerToughness _ -> Nothing
  Modification.ModifyPowerToughness _ -> Nothing
  Modification.GainKeyword _ -> Nothing
  Modification.GainKeywordAtManaCost _ -> Nothing
  Modification.GainEnchant _ -> Nothing
  Modification.LoseEnchant _ -> Nothing
  Modification.GainCastingPermission _ -> Nothing
  Modification.GainAbility _ -> Nothing
  Modification.GainAbilitiesOfSource _ -> Nothing
  Modification.GainKeywordsAmong {} -> Nothing
  Modification.GainCardAbilities _ -> Nothing
  Modification.GainLentKeyword _ -> Nothing
  Modification.GainAbilitiesOfStickers _ -> Nothing
  Modification.LoseAllAbilities _ -> Nothing
  Modification.LoseNamedAbility _ -> Nothing
  Modification.LoseKeyword _ -> Nothing
  Modification.LoseKeywordFamily _ -> Nothing
  Modification.CantHaveKeyword _ -> Nothing
  Modification.LandSubtype {} -> Nothing
  Modification.ChosenSubtype {} -> Nothing
  Modification.CreatureSubtype {} -> Nothing
  Modification.AddEverySubtype _ -> Nothing
  Modification.LoseEverySubtype _ -> Nothing
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> Nothing
  Modification.Subtype {} -> Nothing
  Modification.RemoveSubtype _ -> Nothing
  Modification.CardType {} -> Nothing
  Modification.LoseCardType _ -> Nothing
  Modification.AddSupertype _ -> Nothing
  Modification.RemoveSupertype _ -> Nothing
  Modification.ChangeWord {} -> Nothing
  Modification.ChosenColorWord -> Nothing
  Modification.SetController _ -> Nothing
  Modification.SetControllerToSource _ -> Nothing
  Modification.Colors {} -> Nothing
  Modification.ChosenColor _ -> Nothing
  Modification.SwitchPowerToughness -> Nothing
  Modification.ExchangeTextBoxes -> Nothing
  Modification.AssignCombatDamage _ -> Nothing
  Modification.GrantsController _ -> Nothing
  Modification.TapsCounting {} -> Nothing
  Modification.AssignCombatDamageAs {} -> Nothing
  Modification.Intensify _ -> Nothing
  Modification.LoyaltyIsToughness -> Nothing
  Modification.NotesExiled -> Nothing
  Modification.LethalDamage _ -> Nothing
  Modification.Goaded _ -> Nothing

-- Every filter a live continuous effect asks the reference about
-- (referenceQuery), each once.
referenceQueries :: GameState.GameState -> Set.Set (Filter.Type.Filter Keyword.Type.Keyword)
referenceQueries gs = Set.fromList (Maybe.mapMaybe (referenceQuery . gModification) (gather gs))

-- CR 613.1d: a ChosenSubtype with its source's choice written in, as the
-- family says. A planeswalker type (CR 205.3j) has no arm of its own, so it is
-- the untagged Subtype's.
chosenSubtypeAs :: ChangeMode.ChangeMode -> SubtypeFamily.SubtypeFamily -> Subtype.Type.Subtype -> Modification.Modification ability
chosenSubtypeAs mode family s = case family of
  SubtypeFamily.BasicLandType -> Modification.LandSubtype mode s
  SubtypeFamily.LandType -> Modification.LandSubtype mode s
  SubtypeFamily.NonbasicLandType -> Modification.LandSubtype mode s
  SubtypeFamily.CreatureType -> Modification.CreatureSubtype mode s
  SubtypeFamily.PlaneswalkerType -> Modification.Subtype mode s

-- CR 305.7: does this modification SET a land's subtype, and so strip the land's
-- rules text? Total, like removesAbilities: a new subtype-setting Modification
-- must break this build rather than silently answer False.
setsLandSubtype :: Modification.Modification ability -> Bool
setsLandSubtype m = case m of
  -- CR 305.7: the set strips; its last sentence's add, a land that GAINS a type
  -- in addition to its own, keeps its rules text.
  Modification.LandSubtype mode _ -> case mode of
    ChangeMode.Replace -> True
    ChangeMode.InAddition -> False
  -- CR 305.7 does not care where the type came from: a type chosen as the source
  -- entered (CR 614.1c) strips rules text as a printed one does. A chosen
  -- creature type is CreatureSubtype's answer below.
  Modification.ChosenSubtype _ mode family -> case family of
    SubtypeFamily.BasicLandType -> setsLandSubtype (Modification.LandSubtype mode Subtype.Type.Forest)
    SubtypeFamily.LandType -> setsLandSubtype (Modification.LandSubtype mode Subtype.Type.Forest)
    SubtypeFamily.NonbasicLandType -> setsLandSubtype (Modification.LandSubtype mode Subtype.Type.Desert)
    SubtypeFamily.CreatureType -> False
    SubtypeFamily.PlaneswalkerType -> False
  -- An ability grant is layer 6 and sets no subtype at all.
  Modification.GainAbility _ -> False
  Modification.GainAbilitiesOfSource _ -> False
  Modification.GainKeywordsAmong {} -> False
  Modification.GainCardAbilities _ -> False
  Modification.GainLentKeyword _ -> False
  Modification.GainAbilitiesOfStickers _ -> False
  Modification.GainKeyword _ -> False
  Modification.GainKeywordAtManaCost _ -> False
  Modification.GainEnchant _ -> False
  Modification.LoseEnchant _ -> False
  Modification.GainCastingPermission _ -> False
  -- A control op, not a type change.
  Modification.SetController _ -> False
  Modification.SetControllerToSource _ -> False
  -- The OTHER subtype set: CR 305.7's strip is about a LAND whose subtype is set,
  -- and CR 205.1a/205.1b's creature-type set carries no such clause.
  Modification.CreatureSubtype {} -> False
  Modification.AddEverySubtype _ -> False
  Modification.LoseEverySubtype _ -> False
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> False
  -- Not a SET, so CR 305.7 does not fire whatever family the subtype belongs to
  -- -- the same answer LandSubtype's InAddition gives above, and
  -- Parun.EffectLintSpec keeps CR 205.3i's land types off both arms anyway.
  Modification.Subtype {} -> False
  Modification.RemoveSubtype _ -> False
  -- The CARD-TYPE set or add: CR 305.7 fires on setting a land's SUBTYPE, so
  -- making an object a land does not strip its rules text.
  Modification.CardType {} -> False
  -- The card-type REMOVAL, for the set's reason: CR 305.7 fires on a land's
  -- SUBTYPE being set, and taking a card type away is not that.
  Modification.LoseCardType _ -> False
  -- CR 205.4b changes a supertype and says nothing about subtypes.
  Modification.AddSupertype _ -> False
  Modification.RemoveSupertype _ -> False
  -- CR 612 swaps one word for another inside rules text; it sets no subtype.
  Modification.ChangeWord {} -> False
  Modification.ChosenColorWord -> False
  Modification.LoseAllAbilities _ -> False
  Modification.LoseNamedAbility _ -> False
  Modification.LoseKeyword _ -> False
  Modification.LoseKeywordFamily _ -> False
  Modification.CantHaveKeyword _ -> False
  Modification.SetBasePowerToughness {} -> False
  Modification.ModifyPowerToughness {} -> False
  Modification.SwitchPowerToughness -> False
  Modification.ExchangeTextBoxes -> False
  Modification.AddNamesMatching _ -> False
  Modification.SetName _ -> False
  Modification.InsertNameWords _ -> False
  Modification.HasFullText _ -> False
  Modification.AssignCombatDamage _ -> False
  Modification.AssignCombatDamageAs {} -> False
  Modification.Colors {} -> False
  Modification.ChosenColor _ -> False
  -- An ability-shaping grant, not a type change.
  Modification.GrantsController _ -> False
  Modification.TapsCounting {} -> False
  -- Not a characteristic at all.
  Modification.Intensify _ -> False
  Modification.LoyaltyIsToughness -> False
  Modification.NotesExiled -> False
  Modification.LethalDamage _ -> False
  Modification.Goaded _ -> False

-- Could anything in the game set a land's subtype (CR 305.7)? The cheap test
-- liveAfterLayers takes before it spends a projection, so a superset: a static
-- ability counts whatever its "as long as" clause answers and whoever it is
-- granted to, and a full text (CR 612.6) may bring one.
anySetsLandSubtype :: GameState.GameState -> Bool
anySetsLandSubtype gs =
  let sets m = case m of
        Modification.GainAbility (GrantedAbility.Static inner) -> staticSets inner
        Modification.HasFullText _ -> True
        _ -> setsLandSubtype m
      staticSets sa = Foldable.any sets (StaticAbility.modifications sa)
      fromPermanent oid = Foldable.any staticSets (View.staticAbilitiesOf oid gs) || Foldable.any (staticSets . snd) (View.grantedStaticAbilitiesOf oid gs)
   in Foldable.any (sets . ContinuousEffect.modification) (StoredEffects.continuousEffects (GameState.stored gs))
        || Foldable.any fromPermanent (View.abilitySources gs)

-- Can CR 305.7 take this part's ability before its effect starts to apply? One
-- that started below layer 4 goes on applying (CR 613.6).
strippable :: Gathered -> Bool
strippable c = gRulesText c && gLowest c >= Layer.Type

-- CR 305.7 / 613.8: `cands` less the effects whose ability a land-subtype set
-- removed before they started to apply, and with layer 4's order written on
-- what is left (gOrder), so the readers of the list and every fold over it
-- agree.
--
-- One walk of layer 4 answers for the whole board: projectDecidingFrom's
-- `resolve`, which applies one effect at a time and asks again after each which
-- abilities remain (CR 613.8c). An effect starting in layer 4 is gone if the
-- walk never applied it, and one starting later if its source had lost its
-- rules text by the walk's end. A granted ability is no rules text, so it stays
-- (CR 305.7's "Note"), as does a stored effect (CR 611.2a): the scenario
-- cr-611-2a-urborg-stays-stripped-once-the-unstable-frontier-that-set-it-is-an-island
-- proves that.
--
-- The layer-2 control fold does not ask this -- see controlGrants.
landTypesSettled :: GameState.GameState -> [Gathered] -> [Gathered]
landTypesSettled gs cands =
  let unordered = unorderedTypes cands
      settledBy walk =
        let order = Map.fromList (zip (walkOrder walk) [0 :: Int ..])
            units = zip [0 :: Int ..] (effectUnits (filter ((== Layer.Type) . gLayer) unordered))
            -- One entry per layer-4 part, in the list's order.
            orders = Foldable.concatMap (\(i, u) -> fmap (const (Map.lookup i order)) (NonEmpty.toList u)) units
            applied = Set.fromList (Maybe.mapMaybe (\(i, u) -> Map.lookup i order *> gEffect (NonEmpty.head u)) units)
            lost c = maybe False PC.lostRulesText (Map.lookup (gSource c) (walkBoard walk))
            keep rest c
              | gLayer c == Layer.Type = case rest of
                  Just i : others -> (others, Just c {gOrder = Just i})
                  Nothing : others -> (others, Nothing)
                  [] -> ([], Just c)
              | strippable c && (if gLowest c == Layer.Type then maybe False (\k -> Set.notMember k applied) (gEffect c) else lost c) = (rest, Nothing)
              | otherwise = (rest, Just c)
         in Maybe.catMaybes (snd (Traversable.mapAccumL keep orders unordered))
   in case filter strippable unordered of
        c : _
          | Foldable.any (setsLandSubtype . gModification) unordered ->
              maybe unordered settledBy (snd (snd (projectDecidingFrom View.controlGrants (\_ _ -> id) View.copiableCharacteristics (<= Layer.Type) unordered (gSource c) gs)))
        _ -> unordered

-- `cands` with any earlier walk's order taken off, for a caller about to change
-- the list: the order holds only for the effects it was taken over.
unorderedTypes :: [Gathered] -> [Gathered]
unorderedTypes cands =
  if Foldable.any (Maybe.isJust . gOrder) cands
    then fmap (\c -> c {gOrder = Nothing}) cands
    else cands

-- CR 305.7's strip for a reader OUTSIDE the layer fold. CR 613.10 and CR
-- 613.11 run such readers after the projection is finished, so this may read
-- it. The answer is the fold's own record of the strip, made as the setter
-- applied (setLandSubtypeTo): a setter can move the land out of its own set, as Conversion does, so the finished
-- type line can't say. The scenario
-- cr-305-7-conversion-strips-a-reliquary-tower-prismatic-omen-made-a-mountain
-- proves it. `anySetter` (anySetsLandSubtype) only spares a board without a
-- setter the projection.
liveAfterLayers :: Bool -> ObjectId.ObjectId -> GameState.GameState -> Bool
liveAfterLayers anySetter oid gs = not anySetter || not (PC.lostRulesText (project oid gs))

-- CR 305.7's strip written into `oid`'s finished projection: the rules-text
-- lists the fold leaves to their readers' gates, liveAfterLayers and
-- landTypesSettled, emptied where the land lost its rules text. What a granted
-- list holds stays (CR 305.7's "Note"). An ability CR 613.6 keeps applying is
-- gone all the same: the rule keeps its effect, not the ability.
--
-- For a record read after the gates are gone: the characteristics a seat is
-- shown (Parun.Engine.PlayerView) and last known information (CR 608.2h,
-- Parun.Engine.Event.Leave.lastKnownFrom), which a departed object's sheet is
-- built from.
withRulesTextStrip :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withRulesTextStrip oid gs pc =
  if liveAfterLayers (anySetsLandSubtype gs) oid gs
    then pc
    else
      pc
        { PC.staticAbilities = [],
          PC.playerAbilities = [],
          PC.ruleAbilities = mempty,
          PC.specialActions = [],
          PC.castingCosts = CastingCosts.none,
          PC.castingRestrictions = []
        }

-- CR 612.1: the word swaps the rules text `oid` carries has taken, as one
-- lookup table -- every word paired with the word it ends up as. CR 612.2's
-- family gate is applied where a pair meets a word, not here.
--
-- CR 612.5 / 613.7 / 613.8: under an exchange that text box is not the one
-- `oid` was printed with, and the swaps it has taken are the ones layer 3
-- applied to it wherever it was when each applied. So the answer is read off
-- layer 3 itself (textChangesGiven's `carried`), where exchangeTextBoxFrom carries
-- PC.wordChanges with the text and CR 613.8's dependency order is the
-- fold's own. Parun.ProjectionSpec's "CR 612.5 a Hack made before the exchange
-- moves with Kird Ape's text" proves the carry.
--
-- Composed rather than listed because the swaps apply one after another (CR
-- 613.7) and every reader looks a word up once: Forest -> Island then Island ->
-- Swamp is Forest -> Swamp. Parun.ProjectionSpec's "CR 613.7 two Hacks on Kird
-- Ape compose" proves it.
--
-- Stored resolution effects and the static abilities textChangeStatics walks,
-- so the gather may ask it: a board where no exchange touches `oid` and at most
-- one effect swaps its words needs no fold at all.
textChangesAffecting :: ObjectId.ObjectId -> GameState.GameState -> [(TextWord.TextWord, TextWord.TextWord)]
textChangesAffecting oid gs = textChangesGiven (textChangeStatics gs) oid gs

-- textChangesAffecting with textChangeStatics' answer passed in, so a walk asking
-- it of every permanent (permanentParts) walks the board's static abilities once.
textChangesGiven :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> [(TextWord.TextWord, TextWord.TextWord)]
textChangesGiven statics oid gs =
  let candidates = storedTextCandidates gs <> statics
      swapsOf c = wordSwapsOf (gSource c) gs (gModification c)
      reaches c = affectsGiven (baseView gs) (gSource c) oid (gAffected c) (View.copiableCharacteristics oid gs) gs
      swapping = filter (\c -> not (Foldable.null (swapsOf c)) && reaches c) candidates
      exchanges c = case (gModification c, gAffected c) of
        (Modification.ExchangeTextBoxes, Affected.TheseObjects pair) -> Set.member oid pair
        _ -> False
      pairsOf :: [ChangeWord.ChangeWord] -> [(TextWord.TextWord, TextWord.TextWord)]
      pairsOf = fmap (\c -> (ChangeWord.from c, ChangeWord.to c))
      carried = pairsOf (PC.wordChanges (fst (projectDeciding (<= Layer.Text) candidates oid gs)))
   in case swapping of
        _ : _ : _ -> Rewrite.composeWordChanges carried
        _
          | Foldable.any exchanges candidates -> Rewrite.composeWordChanges carried
          | otherwise -> foldMap (pairsOf . swapsOf) swapping

-- CR 612.1: an ability of `oid` as the text box it carries prints it
-- (printedTextOf), before the text changes affecting `oid` rewrote it -- the same ability under either
-- text, so a memory keyed by it survives the change. An ability no printed one
-- rewrites to (a layer-6 grant, CR 612.3) is its own key. A source that has left
-- answers from its last known information (CR 113.7a), which data/scenarios'
-- harvestrite-host-dying-before-its-trigger-is-placed-still-counts-its-earlier-resolution
-- proves. `rewrite` and
-- `printed` pick the kind: printedTriggeredAbility and activatedAbilityKey.
printedAbility :: (Eq a) => ([(TextWord.TextWord, TextWord.TextWord)] -> a -> a) -> (PC.ProjectedCharacteristics -> [a]) -> ObjectId.ObjectId -> GameState.GameState -> a -> a
printedAbility rewrite printed oid gs ability =
  let changes = case Game.lookupObject oid gs of
        Just _ -> textChangesAffecting oid gs
        Nothing -> foldMap (Rewrite.composeWordChanges . fmap (\c -> (ChangeWord.from c, ChangeWord.to c)) . PC.wordChanges . LastKnown.characteristics) (Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)))
   in if Foldable.null changes then ability else Maybe.fromMaybe ability (Foldable.find (\candidate -> rewrite changes candidate == ability) (printed (printedTextOf oid gs)))

-- CR 612.1: the text box `oid` carries before any word in it was changed: its
-- copiable values', or, where layer 3 replaced it (CR 612.5, 612.6), what that
-- layer leaves with every word change dropped. The scenario
-- data/scenarios/projection/cr-612-5-skinshifter-s-ability-exchanged-to-the-bears-stays-spent-through-a-text-change.json
-- proves the exchange.
printedTextOf :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
printedTextOf oid gs =
  let fullText = mayHaveFullText oid gs
      keepsWords c = gLayer c == Layer.Text && Foldable.null (wordSwapsOf (gSource c) gs (gModification c))
      unworded eff = eff {ContinuousEffect.textBoxes = fmap (fmap (\box -> box {TextBox.wordChanges = []})) (ContinuousEffect.textBoxes eff)}
      asPrinted = gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = fmap unworded (StoredEffects.continuousEffects (GameState.stored gs))}}
   in if fullText
        then fst (projectDecidingFrom View.controlGrants noncreaturePT textBoxSeed (<= Layer.Text) (filter keepsWords (gather gs)) oid asPrinted)
        else maybe (textBoxSeed oid gs) (TextBox.text . snd) (Game.textBoxOn oid gs)

-- CR 113.2c: which triggered ability a memory of one is kept under (its chosen
-- modes): the acquisition it came with, since an ability copied again is a new
-- one
-- (docs/decisions/an-ability-copied-again-is-a-new-ability-for-what-is-remembered-of-it.md),
-- and the ability as printed.
triggeredAbilityKey :: ObjectId.ObjectId -> GameState.GameState -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> (Acquisition.Acquisition, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
triggeredAbilityKey oid gs ability =
  let name = TriggeredAbility.name ability
   in (Game.rememberedUnder name (Game.acquisitionFor name oid gs), printedTriggeredAbility oid gs ability)

-- printedAbility for a triggered ability. data/scenarios'
-- captive-audience-remembers-its-modes-through-a-text-change proves it.
printedTriggeredAbility :: ObjectId.ObjectId -> GameState.GameState -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
printedTriggeredAbility = printedAbility Rewrite.rewriteTriggeredAbility PC.triggeredAbilities

-- triggeredAbilityKey for an activated ability: CR 602.5b's counted riders
-- (Object.activatedOnce, TurnRegisters.activatedThisTurn) and Object.chosenModes.
-- data/scenarios' mild-mannered-librarian-* and skinshifter-* text-change pairs
-- prove the printed half, spent before the change and after, and
-- lazav-copying-basking-rootwalla-again-* the acquisition.
activatedAbilityKey :: ObjectId.ObjectId -> GameState.GameState -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
activatedAbilityKey oid gs ability =
  let name = ActivatedAbility.name ability
   in (Game.rememberedUnder name (Game.acquisitionFor name oid gs), printedAbility Rewrite.rewriteActivatedAbility PC.activatedAbilities oid gs ability)

-- printedTriggeredAbility where a text change rewrote the ability, and Nothing
-- where none did, for the records that freeze it (TriggeredAbilitySource.printed,
-- AbilityTriggered.printed).
unrewrittenTriggeredAbility :: ObjectId.ObjectId -> GameState.GameState -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
unrewrittenTriggeredAbility oid gs ability = Foldable.find (/= ability) [printedTriggeredAbility oid gs ability]

-- CR 613.1c: the stored resolution effects' layer-3 parts, gathered WITHOUT
-- gather, which asks textChangesAffecting.
storedTextCandidates :: GameState.GameState -> [Gathered]
storedTextCandidates gs =
  let candidate eff =
        let m = ContinuousEffect.modification eff
         in if layer m == Layer.Text
              then
                Just
                  MkGathered
                    { gEffect = Nothing,
                      gSource = ContinuousEffect.source eff,
                      gAffected = ContinuousEffect.affected eff,
                      gLayer = Layer.Text,
                      gLowest = Layer.Text,
                      gTimestamp = ContinuousEffect.timestamp eff,
                      gDefining = False,
                      gCounter = False,
                      gRulesText = False,
                      gOrder = Nothing,
                      gModification = m,
                      gClause = Nothing
                    }
              else Nothing
   in Maybe.mapMaybe candidate (StoredEffects.continuousEffects (GameState.stored gs))

-- CR 612.1 / 613.1c: the word swaps permanents' static abilities make (Swirl
-- the Mists), each at CR 613.7a's timestamp, for a reader OUTSIDE the layer
-- fold. The "as long as" clause (CR 611.3a) is judged against gather's seed
-- list, and forced only for a
-- word-swapping ability that carries one.
textChangeStatics :: GameState.GameState -> [Gathered]
textChangeStatics gs = textChangeStaticsGiven (conditionHolds (gatherUngated gs) gs) (View.abilitySources gs) gs

-- textChangeStatics with the clause answered by `functioning`, for a caller
-- inside the fold, which passes its own pass's gate: the seed pass's open one
-- never re-enters gather. Projection-free otherwise, controlGrants' walk: the
-- abilities are read as printed, and no layer-6 removal is asked, which applies
-- after layer 3 (CR 613.1c, 613.1f). The clause is rewritten by stored text
-- changes only, since a static one's would ask this list. data/scenarios'
-- cr-611-3a-a-conditional-text-change-rewrites-kird-ape-* proves the gate.
--
-- Not implemented: a granted static ability is not walked (gap #8083).
textChangeStaticsGiven :: (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> [ObjectId.ObjectId] -> GameState.GameState -> [Gathered]
textChangeStaticsGiven functioning sources gs =
  let partsOf permId = case Game.lookupObject permId gs of
        Nothing -> []
        Just permObj ->
          let lives sa = staticLives (functioning permId) (textChangesGiven [] permId gs) (Foldable.minimum (fmap layer (StaticAbility.modifications sa))) sa
           in do
                sa <- View.staticAbilitiesOf permId gs
                Monad.guard (View.functionsFromZone Zone.Battlefield sa)
                m <- NonEmpty.toList (StaticAbility.modifications sa)
                Monad.guard (not (Foldable.null (wordSwapsOf permId gs m)))
                Monad.guard (lives sa)
                pure
                  ( MkGathered
                      { gEffect = Nothing,
                        gSource = permId,
                        gAffected = StaticAbility.affected sa,
                        gLayer = Layer.Text,
                        gLowest = Layer.Text,
                        gTimestamp = View.staticTimestampOf permId permObj gs,
                        gDefining = False,
                        gCounter = False,
                        gRulesText = False,
                        gOrder = Nothing,
                        gModification = m,
                        gClause = Nothing
                      }
                  )
   in Foldable.concatMap partsOf sources

-- The CR 612 word swap a modification makes, for CR 613.8a's exact test between
-- two of them (projectDecidingFrom's changesText).
wordSwapOf :: Rewrite.Modification -> Maybe (TextWord.TextWord, TextWord.TextWord)
wordSwapOf m = case m of
  Modification.ChangeWord (ChangeWord.MkChangeWord from to) -> Just (from, to)
  _ -> Nothing

-- Every continuous effect in the game: stored resolution effects, plus every
-- battlefield permanent's static abilities (CR 613.7a, with the permanent's own
-- timestamp), dropping a permanent whose static abilities are not live (CR
-- 305.7). Not filtered by object here -- project filters per layer against the
-- partial.
--
-- CR 613.6: the affected set belongs to the EFFECT rather than each of its parts,
-- so the parts of one static ability all carry that ability's key. A stored
-- effect or counter is a single part and carries none.
--
-- Three ability losses. CR 305.7's land-subtype strip drops an ability that had
-- not started applying; landTypesSettled answers it on each list gatherGiven
-- builds, but for a seed holding a clause (gatherUngated). CR 613.1f's layer-6
-- removal (abilitiesRemovedBy) drops only an ability with no part below layer 6
-- (removalReaches), whatever zone its object is in, and the "as long as" gate
-- (CR 611.3a) drops one whose clause is currently false. Neither of the first
-- two touches a stored effect or a counter (CR 611.2a; CR 122.1a/613.4c). The
-- last two need a projection of the finished list, so they are answered against
-- the SEED list below, which is built with both gates open -- nothing here
-- re-enters gather. The layer-6 removal reads the seed with each clause asked
-- (gatedFrom).
gather :: GameState.GameState -> [Gathered]
gather gs =
  let ungated = gatherUngated gs
   in -- Almost every board has no ability-removing effect and no conditional
      -- static ability, and then the gathered list IS the ungated one.
      if Foldable.any (removesAbilities . gModification) ungated || anyConditional ungated
        then
          let functioning = conditionHolds ungated gs
              (stripped, waited) = layerSixGate functioning ungated gs
           in gatherGiven landTypesSettled stripped waited functioning gs
        else ungated

-- | CR 601.2b / 613.1f: the filters by which layer-6 effects choose objects off
-- the battlefield, a spell among them -- every gate open, a superset.
offBattlefieldAbilityFilters :: GameState.GameState -> [Filter.Type.Filter Keyword.Type.Keyword]
offBattlefieldAbilityFilters gs =
  let filterOf affected = case affected of
        Affected.MatchingAnywhere criterion -> [criterion]
        Affected.MatchingOffBattlefield criterion _ _ -> [criterion]
        Affected.TheseObjects _ -> []
        Affected.Matching _ -> []
        Affected.Attached -> []
        Affected.AttachedPlayerControls _ -> []
        Affected.PlayedThisWay _ -> []
   in Foldable.concatMap (filterOf . gAffected) (filter ((== Layer.Ability) . gLayer) (gatherUngated gs))

-- gather's seed pass: every effect gathered with every gate open, whatever its
-- "as long as" clause (CR 611.3a) and whatever layer-6 effect removes it (CR
-- 613.1f). CR 305.7's strip waits too while the list holds a clause, since a
-- setter whose clause is false removes nothing (CR 604.2): conditionHolds
-- settles it once each peer's clause is asked. The scenario
-- cr-604-2-zhao-with-no-counter-leaves-yavimaya-a-forest-for-kird-ape proves
-- it. With no clause anywhere the list is gather's answer, so it is settled.
gatherUngated :: GameState.GameState -> [Gathered]
gatherUngated =
  let settledUnlessConditional gs cands = if Foldable.any (Maybe.isJust . gClause) cands then cands else landTypesSettled gs cands
   in gatherGiven settledUnlessConditional (\_ _ _ -> False) (const False) alwaysFunctioning

-- The open "as long as" gate (CR 611.3a): every "as long as" clause answered
-- true without being looked at. What the seed pass gets, so the list the real
-- gate reads is the widest one and never leaves gather to re-enter itself. A
-- part kept there wrongly can make a clause asking "no other" or "has" read
-- true, so conditionHolds asks each peer's own clause again before reading
-- it, and layerSixGate reads a list with every clause asked (gatedFrom).
alwaysFunctioning :: ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool
alwaysFunctioning _ _ _ _ = True

-- Does any part of gather's seed list carry an "as long as" clause (CR 611.3a),
-- or grant a static ability that does? With every gate open the list holds a
-- part of each ability gather could keep, a copy's included (CR 707.2a), so
-- without one no gate has a clause to ask.
anyConditional :: [Gathered] -> Bool
anyConditional = Foldable.any (\part -> Maybe.isJust (gClause part) || grantsCondition (gModification part))

-- CR 601.2a: can a permanent's projection turn on which cards lie off the
-- battlefield, one of which a cast is about to put on the stack? `pcs` is
-- projectBoard's first map of `gs`. Every gate open (gatherUngated), so a
-- superset: Parun.Engine.Cast.castableSpellsGiven shares one projection among an
-- enumeration's casts only where this is False.
projectsByCards :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Bool
projectsByCards pcs gs =
  let -- A permanent's own CDA is no gathered part (projectDecidingFrom).
      definedByCards cda = quantityReadsCards (CharacteristicPT.power cda) || quantityReadsCards (CharacteristicPT.toughness cda)
      -- CR 113.6b: a static ability of the card itself, functioning where it is
      -- cast from (Anger). A stored effect or a counter outlives its source's move.
      stated part = Maybe.isJust (gEffect part) && Foldable.notElem (Game.zoneOf (gSource part) gs) [Just Zone.Battlefield, Just Zone.Stack] && Game.isCardObject (gSource part) gs
      reaches part = case gAffected part of
        Affected.MatchingOffBattlefield {} -> False
        Affected.Matching criterion -> not (confinedToSource criterion && Game.zoneOf (gSource part) gs /= Just Zone.Battlefield)
        Affected.MatchingAnywhere criterion -> not (confinedToSource criterion && Game.zoneOf (gSource part) gs /= Just Zone.Battlefield)
        _ -> True
      confinedToSource criterion = case criterion of
        Filter.Type.IsSource -> True
        Filter.Type.And conjuncts -> Foldable.any confinedToSource conjuncts
        _ -> False
      affectedReadsCards = Monoid.getAny . Const.getConst . Children.affectedChildren (Children.MkAffectedChildren {Children.affectedObjects = \_ -> Const.Const mempty, Children.affectedFilter = Const.Const . Monoid.Any . filterReadsCards, Children.affectedDuration = \_ -> Const.Const mempty, Children.affectedOrdinal = \_ -> Const.Const mempty, Children.affectedAmount = Const.Const . Monoid.Any . quantityReadsCards})
      readsCards part = stated part || Foldable.any conditionReadsCards (gClause part) || affectedReadsCards (gAffected part) || modificationReadsCards (gModification part)
   in Foldable.any (Foldable.any definedByCards . PC.characteristicPT) pcs || Foldable.any (\part -> reaches part && readsCards part) (gatherUngated gs)

-- CR 601.2a: gather's list for every board proposing a cast of `oid` from a
-- hand in `gs`, on which it lies or is on the stack, where that is the list
-- `gs` has, `ungated` (gatherUngated): only the card's object and zone tell the
-- boards apart, so nothing it bears may be gathered and no gate or round of
-- gather may read a board. Nothing wherever that is not plain. The filters and
-- quantities in the list are asked of the board projected on (projectFrom).
-- Parun.CastSpec's "#435 castableSpells agrees with the per-card castable on a
-- mixed hand" holds it against each proposal's own gather, and "a hand card's
-- proposal shares the board's gather only where neither can change it" proves
-- both refusals.
gatheredAsProposed :: [Gathered] -> GameState.GameState -> ObjectId.ObjectId -> Maybe [Gathered]
gatheredAsProposed ungated gs =
  let readsBoard part =
        removesAbilities (gModification part)
          || setsLandSubtype (gModification part)
          || gLayer part == Layer.Text
          || ( case gModification part of
                 Modification.GainAbility (GrantedAbility.Static _) -> True
                 _ -> False
             )
      settled = not (anyConditional ungated || Foldable.any readsBoard ungated) && Foldable.null (StoredEffects.copyEffects (GameState.stored gs))
      bearsNothing obj card =
        Object.zone obj == Zone.Hand
          && not (Facing.isFaceDown (Object.facing obj))
          && Maybe.isNothing (Game.copyStampOf obj)
          && not (Object.bestowed obj)
          && Foldable.null (Object.castGrants obj)
          && Foldable.null (Object.counters obj)
          && Seq.null (Object.stickers obj)
          && Foldable.all (Foldable.null . Face.staticAbilities) (Card.Type.faces card)
   in \oid -> case (Game.lookupObject oid gs, Game.cardOf oid gs) of
        (Just obj, Just card) | settled && bearsNothing obj card -> Just ungated
        _ -> Nothing

-- CR 400.1: does this scope list what a zone off the battlefield holds? One
-- naming no zone counts as reading one.
scopeReadsCards :: Scope.Scope keyword -> Bool
scopeReadsCards scope = case scope of
  Scope.InZone inZone -> InZone.zone inZone /= Zone.Battlefield
  Scope.InPosition _ inZone -> InZone.zone inZone /= Zone.Battlefield
  Scope.Anywhere -> True
  Scope.InHistory _ -> False
  Scope.OverPlayers _ -> False
  Scope.OverBound _ _ -> False
  Scope.AsTurnBegan _ -> False

-- Does this quantity turn on which cards lie off the battlefield: a count's
-- scope, a linked exile pile (CR 607.2a), or a player picked by their cards?
quantityReadsCards :: Quantity.Type.Quantity -> Bool
quantityReadsCards =
  let measured measure = case measure of
        PlayerMeasure.CardsInHand -> True
        PlayerMeasure.TopCardOfLibrary _ -> True
        PlayerMeasure.PermanentsControlled -> False
        PlayerMeasure.CountersOf _ -> False
        PlayerMeasure.LifeTotal -> False
        PlayerMeasure.ChosenNumber -> False
      named ref = case ref of
        PlayerRef.Superlative superlative -> measured (Superlative.measure superlative)
        PlayerRef.OwnersOfExiledBy {} -> True
        PlayerRef.AtGrant inner -> named inner
        PlayerRef.Together refs -> Foldable.any named refs
        _ -> False
      own quantity = case quantity of
        Quantity.Type.AgainstExiledPile _ -> True
        Quantity.Type.AgainstLastCardExiledWith _ -> True
        _ -> False
      nested =
        (Children.descendingQuantities (Const.Const . Monoid.Any . quantityReadsCards))
          { Children.nest = Const.Const . Monoid.Any . filterReadsCards,
            Children.scope = Const.Const . Monoid.Any . scopeReadsCards,
            Children.player = Const.Const . Monoid.Any . named
          }
   in \quantity -> own quantity || Monoid.getAny (Const.getConst (Children.quantityChildren nested quantity))

-- quantityReadsCards of every quantity an "as long as" clause compares.
conditionReadsCards :: Condition.Type.Condition -> Bool
conditionReadsCards =
  Monoid.getAny
    . Const.getConst
    . Children.conditionChildren
      Children.conditionLeaves
        { Children.conditionQuantity = Const.Const . Monoid.Any . quantityReadsCards,
          Children.conditionNested = Const.Const . Monoid.Any . conditionReadsCards
        }

-- Does this filter judge its candidate against cards off the battlefield: a
-- player by their zone (CR 400.1), or an object by a group of cards?
filterReadsCards :: Filter.Type.Filter Keyword.Type.Keyword -> Bool
filterReadsCards criterion =
  let pooled pool = case pool of
        AnchorPool.ExiledCards -> True
        AnchorPool.GraveyardCards -> True
        AnchorPool.LibraryTops -> True
        AnchorPool.Permanents -> False
        AnchorPool.SpellsCastThisTurn -> False
        AnchorPool.BoundAt _ -> False
      own = case criterion of
        Filter.Type.CardsInZone zone _ _ -> zone /= Zone.Battlefield
        Filter.Type.Shares _ (Anchor.AnyObject _ pool _ _) -> pooled pool
        _ -> False
   in own || Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . filterReadsCards)) criterion))

-- Does what this modification gives turn on which cards lie off the
-- battlefield: a number, a lender (Necrotic Ooze) or a text (CR 612.6)?
modificationReadsCards :: Rewrite.Modification -> Bool
modificationReadsCards modification =
  let own = case modification of
        Modification.GainKeywordsAmong _ holders _ -> case holders of
          KeywordHolders.InZone zone -> zone /= Zone.Battlefield
          -- CR 608.2i: a card that has left exile still counts.
          KeywordHolders.EverExiledWithSource -> False
        Modification.GainCardAbilities lent -> case CardAbilities.from lent of
          LentCards.InExile -> True
          LentCards.TopOfYourLibrary -> True
          LentCards.InGraveyards -> True
          LentCards.OnTheBattlefield -> False
          LentCards.Bound -> False
        Modification.HasFullText _ -> True
        Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> True
        _ -> False
      nested = Children.modificationLeaves {Children.modificationFilter = Const.Const . Monoid.Any . filterReadsCards, Children.modificationQuantity = Const.Const . Monoid.Any . quantityReadsCards}
   in own || Monoid.getAny (Const.getConst (Children.modificationChildren nested modification))

-- CR 611.3a: does this static ability carry an "as long as" clause, or grant a
-- static ability that does? The granted one is gathered too (withStaticGrants),
-- so its clause needs the gate as much as a printed one. Sedge Sliver's "This
-- creature gets +1/+1 as long as you control a Swamp" is the grant.
carriesCondition :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility card) -> Bool
carriesCondition sa = Maybe.isJust (StaticAbility.condition sa) || Foldable.any grantsCondition (StaticAbility.modifications sa)

-- Does this modification grant a static ability carrying such a clause?
grantsCondition :: Modification.Modification (GrantedAbility.GrantedAbility card) -> Bool
grantsCondition m = case m of
  Modification.GainAbility (GrantedAbility.Static inner) -> carriesCondition inner
  -- CR 612.6: the top card's static abilities are gathered too, and any
  -- of them may carry a clause. A regression fence: Volrath's
  -- Shapeshifter's own ability is conditional, so the gate is on anyway.
  Modification.HasFullText _ -> True
  _ -> False

-- CR 611.3a: is this static ability's "as long as" clause true right now?
--
-- The VIEW runs through the ability's own lowest layer -- CR 613.6's decision
-- point -- with every effect there but the ability's own parts (`own`). So Kird
-- Ape's layer-7c clause reads a Forest through layers 1-6 and 7c's other
-- effects. The same layer is read because an effect there that would change the
-- clause's answer changes the ability's existence, so CR 613.8a makes the
-- ability depend on it and CR 613.8b applies it first: Manor Gargoyle's
-- indestructible ends with a later "loses defender", as the scenario
-- manor-gargoyle-loses-indestructible-with-defender proves. Its own parts are
-- left out because an effect cannot decide its own existence, and the layers
-- above are not read, which is what makes the nesting terminate. That exclusion
-- is a REGRESSION FENCE: mutating it away left the suite green (2026-12-07), no
-- card in data/cards changing its own clause's answer at its own layer.
--
-- CR 109.5: "you" is the SOURCE's controller, and the condition is evaluated
-- against the source, framed by it (Parun.Engine.SourceContext): its CR 303.4b
-- host is read live, so an Aura moved by CR 701.3a names its new host on the
-- next pass.
conditionHolds :: [Gathered] -> GameState.GameState -> ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool
conditionHolds cands gs =
  let -- `cands` is the seed list, every clause open (alwaysFunctioning), so a
      -- peer read from it applies even when its own clause is false. Each
      -- admitted peer with a clause is therefore asked it before it is read:
      -- Ray of Frost with its host not red takes nothing from Manor Gargoyle,
      -- and Heliod at devotion five stays a creature for Predator's Gambit. The
      -- scenarios
      -- manor-gargoyle-keeps-indestructible-under-ray-of-frost-while-it-is-not-red
      -- and predators-gambit-gives-no-intimidate-beside-heliod-at-devotion-five
      -- prove it.
      --
      -- Every keyed clause is settled once per partial application rather than
      -- once per asker, one layer at a time: a layer's answers read only lower
      -- layers' (`settled` is lazy, so the knot ends) and, for a peer decided
      -- at the same layer, the previous answer in a sweep run in timestamp
      -- order from every clause false until nothing changes. A same-layer
      -- chain ends at its dependency's answer (CR 613.8a/b): Aerial Engineer
      -- without an artifact keeps flying off a Sakashima copying Escaped
      -- Shapeshifter, and so off the Shapeshifter it reads, as the scenario
      -- escaped-shapeshifter-lacks-flying-down-a-chain-ending-at-an-aerial-engineer-without-an-artifact
      -- proves. A layer of n clauses settles within n + 1 sweeps when no loop
      -- joins them.
      --
      -- A layer that does not settle holds a dependency loop (CR 613.8a), so it
      -- is solved again a component at a time: a clause depends on a peer
      -- whose answer, flipped in any sweep's state, flips its own; the
      -- components run dependencies first, and a loop among them that does
      -- not settle either is applied in timestamp order (CR 613.8b), one sweep
      -- from its members unapplied. The scenario
      -- cr-613-8b-a-ring-of-as-long-as-clauses-applies-in-timestamp-order
      -- proves it;
      -- docs/synthetic-readings/when-a-same-layer-as-long-as-clause-depends-on-another.md
      -- has the reading.
      reps =
        Map.fromList
          ( do
              c <- cands
              Monad.guard (Maybe.isJust (gClause c))
              Just k <- [gEffect c]
              pure (k, c)
          )
      byLayer = Map.fromListWith (<>) (fmap (\c -> (gLowest c, [c])) (Map.elems reps))
      settled = Map.Lazy.map settle byLayer
      settle peers =
        let ordered = inTimestampOrder peers
            unapplied = Map.fromList (fmap (\k -> (k, False)) (Maybe.mapMaybe gEffect ordered))
            evalIn state c = case gClause c of
              Just clause -> holdsGiven (answerIn state) (gSource c) (gLowest c) (effectModifications cands c) clause
              Nothing -> True
            step state c = maybe state (\k -> Map.insert k (evalIn state c) state) (gEffect c)
            sweep members state = Foldable.foldl' step state members
            -- Right the settled state, or Left every state the sweeps visited.
            settleFrom members start =
              let states = take (Foldable.length members + 2) (iterate (sweep members) start)
               in case filter (uncurry (==)) (zip states (drop 1 states)) of
                    (_, s) : _ -> Right s
                    [] -> Left states
            flips visited c d = case gEffect d of
              Just kd | gEffect d /= gEffect c -> Foldable.any (\s -> evalIn (Map.insert kd True s) c /= evalIn (Map.insert kd False s) c) visited
              _ -> False
            byComponent visited =
              let dependencies c = Maybe.mapMaybe gEffect (filter (flips visited c) ordered)
                  graph = Maybe.mapMaybe (\c -> fmap (\k -> (c, k, dependencies c)) (gEffect c)) ordered
                  solve state component = case component of
                    Graph.AcyclicSCC c -> step state c
                    Graph.CyclicSCC cs ->
                      let members = inTimestampOrder cs
                          start = Foldable.foldl' (\st c -> maybe st (\k -> Map.insert k False st) (gEffect c)) state members
                       in Either.fromRight (sweep members start) (settleFrom members start)
               in Foldable.foldl' solve unapplied (Graph.stronglyConnComp graph)
         in either byComponent id (settleFrom ordered unapplied)
      inTimestampOrder = List.sortOn (\c -> (gTimestamp c, gEffect c))
      -- CR 614.12: while an entry loop runs, a clause is asked of the board the
      -- permanent has yet to enter, and only that permanent is read live with
      -- its own static abilities, as viewAsEntering has it. The scenario
      -- cr-614-12-klothys-entering-does-not-count-her-own-symbols-for-riot
      -- proves the board. The live read, and dropping that permanent's static
      -- abilities from the rest, are regression fences.
      board = boardAsEntering gs
      subjects = Map.keysSet (Scratch.enteringSubjects (GameState.scratch gs))
      answerIn state c = maybe True (\k -> Map.findWithDefault True k state) (gEffect c)
      peerHolds c = answerIn (Map.Lazy.findWithDefault Map.empty (gLowest c) settled) c
      -- `sameLayer` answers a peer whose clause is decided at the asker's own
      -- layer. A peer decided lower is settled already (peerHolds), and its
      -- answer does not depend on the asker, whose parts all sit above the
      -- layers that peer's view admits.
      holdsGiven sameLayer src lowest own clause =
        let others = filter (\c -> gSource c /= src || Foldable.notElem (gModification c) own) cands
            lives c = case gClause c of
              Nothing -> True
              Just _
                | gLayer c > lowest -> True
                | gLowest c < lowest -> peerHolds c
                | otherwise -> sameLayer c
            through = case clauseReadsThrough clause of
              Just bound -> min lowest bound
              Nothing -> lowest
            living = filter lives others
            -- CR 305.7's strip, which the seed leaves open, by the setters left
            -- once the clauses are asked. It reads nothing above layer 4 and
            -- drops nothing below, so a clause read lower needs none. The
            -- scenario
            -- cr-305-7-zhao-with-a-conqueror-counter-ends-galerider-sliver-for-escaped-shapeshifter
            -- proves it.
            settledOn b = if through >= Layer.Type then landTypesSettled b else id
            live = viewAdmitting (View.controlGrants gs) (<= through) (settledOn gs living) gs
            beside = viewAdmitting (View.controlGrants board) (<= through) (settledOn board (filter (\c -> Set.notMember (gSource c) subjects) living)) board
            viewOf oid = if Set.member oid subjects then live oid else beside oid
         in Condition.holds viewOf (SourceContext.staticContext viewOf gs (View.controllerOf src gs) src) board src clause
      -- An asker whose clause the sweep settled takes that answer rather than
      -- reading its peers again: in a layer holding a loop, one applied in
      -- timestamp order need not match a fresh read, and elsewhere the two
      -- agree, the answers being a fixed point. Matched on the same parts and
      -- clause, so an asker the seed gathered differently reads afresh.
      asked src lowest own clause = Foldable.find (\c -> gSource c == src && gLowest c == lowest && gClause c == Just clause && sameParts own (effectModifications cands c)) (Map.elems reps)
      sameParts xs ys = Foldable.all (\x -> Foldable.elem x ys) xs && Foldable.all (\y -> Foldable.elem y xs) ys
   in \src lowest own clause ->
        let atLayer = Map.Lazy.findWithDefault Map.empty lowest settled
            settledAnswer = asked src lowest own clause >>= gEffect >>= (\k -> Map.lookup k atLayer)
         in Maybe.fromMaybe (holdsGiven (answerIn atLayer) src lowest own clause) settledAnswer

-- The highest layer whose writes an "as long as" clause (CR 611.3a) can read,
-- or Nothing where that is not known. conditionHolds reads the clause through
-- no higher than this, since the layers above it write nothing the clause reads
-- and so cannot change its answer (CR 613.1): Kird Ape's "you control a Forest"
-- stops at layer 4. A performance bound, never an answer: a shape not listed
-- here reads through its own lowest layer, so only an arm below can be wrong,
-- and it would be by reading a characteristic a higher layer writes.
clauseReadsThrough :: Condition.Type.Condition -> Maybe Layer.Layer
clauseReadsThrough condition =
  let highest xs = fmap (Foldable.foldl' max Layer.Copy) (sequenceA xs)
      quantity q = case q of
        Quantity.Type.Literal _ -> Just Layer.Copy
        -- CR 700.5: mana costs and control, which only copy, control and
        -- text-changing effects write (Parun.Engine.Quantity's Devotion arm).
        Quantity.Type.Devotion _ -> Just Layer.Text
        Quantity.Type.Count (Count.Type.MkCount (Scope.InZone _) f Aggregation.Members) -> filterThrough f
        _ -> Nothing
      filterThrough f = case f of
        Filter.Type.And fs -> highest (fmap filterThrough fs)
        Filter.Type.Or fs -> highest (fmap filterThrough fs)
        Filter.Type.Not g -> filterThrough g
        -- CR 613.1d.
        Filter.Type.HasCardType _ -> Just Layer.Type
        Filter.Type.HasSupertype _ -> Just Layer.Type
        Filter.Type.HasSubtype _ -> Just Layer.Type
        -- CR 613.1b.
        Filter.Type.HeldBy _ _ -> Just Layer.Control
        Filter.Type.IsInZone _ -> Just Layer.Copy
        _ -> Nothing
   in case condition of
        Condition.Type.Compares (Compares.MkCompares measured _ threshold) -> highest [quantity measured, quantity threshold]
        Condition.Type.Any cs -> highest (fmap clauseReadsThrough cs)
        Condition.Type.All cs -> highest (fmap clauseReadsThrough cs)
        Condition.Type.During _ -> Just Layer.Copy
        Condition.Type.IsNumber _ q -> quantity q

-- The modifications of every part of `c`'s effect (CR 613.6), `c`'s own first.
effectModifications :: [Gathered] -> Gathered -> NonEmpty.NonEmpty Rewrite.Modification
effectModifications cands c = gModification c :| fmap gModification (filter (\d -> gSource d == gSource c && gEffect d == gEffect c) cands)

-- CR 614.12: the board a determination about an entering permanent reads --
-- this state with every materialized-but-not-entered permanent taken out of the
-- battlefield index, both the subject of a running entry loop
-- (Scratch.enteringSubjects) and its batch (Scratch.enteringBeside).
--
-- The BATTLEFIELD INDEX rather than a filtered candidate list, because the rule
-- is about what is on the battlefield rather than about one kind of question:
-- Game.zoneMembers is the road every Filter, Quantity and Count takes to the
-- board, so subtracting there reaches a card-authored condition however it
-- counts. GameState.objects is left alone -- the ids still name objects, which
-- is what lets `fullView` describe the entering permanent while this makes it
-- uncountable.
--
-- The two shapes the rules state, and this engine's third:
--
--   * "If one of these lands enters the battlefield at the same time as one or
--     more other lands ... it doesn't take those lands into consideration"
--     (Blackcleave Cliffs, Gatherer 2023-02-04) -- the batch.
--   * "Because Frontier Mastodon isn't on the battlefield at this time, it
--     won't count itself" (Gatherer 2014-11-24) -- the subject.
--   * A NESTED entry's outer subject: an entry rewrite that runs another entry
--     (EntryRewrite.ActOnPermanents, RunEffects) leaves the outer permanent
--     uncountable too, because runEntry inserts into this set rather than writing
--     it. No board observes that leg -- no card-authored board-counting entry
--     condition in data/cards sits under either rewrite, neither of the two on a
--     permanent's static ability (Dust Animus, Frontier Mastodon) nor the one on
--     a floating row (Synthetic Magnetic Lockdown) -- so it is a regression
--     fence rather than a proven
--     behaviour. The outer BATCH is not covered: runEntry writes enteringBeside,
--     as abilitySources has always read it.
--
-- Every determination made WHILE an entry loop runs reads this board, not only
-- the one about the entering permanent: a rewrite that runs a sacrifice or
-- resolves a card's effects can reach another replacement, and the permanent is
-- no more on the battlefield for that one than for its own.
--
-- The subject, and every sibling that has already moved (Scratch.enteredFrom),
-- is put back in the zone it left (Game.returnToOrigin), since the count is made
-- before it moves: Undergrowth Scavenger's ruling, "if Undergrowth Scavenger
-- enters the battlefield from a graveyard, it will count itself". Restored
-- newest first, so each index reads the pile as the one restored after it left
-- it. The scenarios
-- undergrowth-scavenger-returned-from-a-graveyard-counts-itself,
-- embodiment-of-agonies-returned-from-a-graveyard-counts-its-own-mana-cost and
-- undergrowth-scavengers-returned-together-count-each-other prove it.
--
-- So is one that moved elsewhere instead (movedBeside), out of the zone it is
-- in now, whichever of the two moved first.
--
-- A sibling is also the card it was there, not the permanent it became: its
-- object is a new incarnation in that zone (CR 400.7), so neither its copy
-- stamp nor a battlefield-only effect reaches its view (the Arsenal Thresher
-- and Port Town rulings reveal a card entering from hand).
-- arsenal-thresher-entering-beside-a-clone-of-an-ornithopter-is-not-offered-it
-- proves it, and port-town-entering-beside-a-forest-dryad-made-an-island-is-not-offered
-- the battlefield subtraction. The counters it had there it has here (CR
-- 122.1a), which
-- ambitious-dragonborn-returned-beside-skullbriar-counts-the-counters-it-had-in-the-graveyard
-- proves. The subjects keep their objects: each is
-- mid-entry, and its own replacements read them.
--
-- Answers `gs` unchanged outside an entry loop, where both sets are empty, so
-- the ordinary board is untouched.
boardAsEntering :: GameState.GameState -> GameState.GameState
boardAsEntering gs =
  let subjects = Scratch.enteringSubjects (GameState.scratch gs)
      entering = Set.union (Scratch.enteringBeside (GameState.scratch gs)) (Map.keysSet subjects)
      siblings = movedBeside gs
      origins = Map.union (Map.mapMaybe id subjects) siblings
      -- Each out of where it is just before it goes back, since the index of
      -- one moved later was read with it there.
      putBack oid origin = Game.returnToOrigin oid origin . Game.removeFromZones oid
      returned = Map.foldrWithKey putBack gs origins
      asCard origin obj = (Object.newIncarnation obj) {Object.zone = EntryOrigin.zone origin, Object.counters = EntryOrigin.counters origin, Object.counterTimestamps = Object.counterTimestamps obj}
      cards = Map.foldrWithKey (\oid origin -> Map.adjust (asCard origin) oid) (GameState.objects gs) siblings
   in if Set.null entering
        then gs
        else returned {GameState.battlefield = Set.difference (GameState.battlefield gs) entering, GameState.objects = cards}

-- CR 614.12a / 400.7: boardAsEntering, with each sibling that has already moved
-- under the id its card had in the zone it left (cardsMoved), so what that card
-- did before the move and what is linked to it are still read off it. The
-- scenario
-- cr-614-12a-ezri-dax-returned-beside-a-creature-that-died-with-her-may-copy-it
-- proves it.
cardsAsEntering :: GameState.GameState -> GameState.GameState
cardsAsEntering gs =
  let moved = cardsMoved gs
      was oid = Map.findWithDefault oid oid moved
      board = boardAsEntering gs
   in if Map.null moved
        then board
        else
          board
            { GameState.objects = Map.mapKeys was (GameState.objects board),
              GameState.library = fmap (fmap was) (GameState.library board),
              GameState.hand = fmap (fmap was) (GameState.hand board),
              GameState.graveyard = fmap (fmap was) (GameState.graveyard board),
              GameState.exile = Set.map was (GameState.exile board),
              GameState.command = Set.map was (GameState.command board),
              GameState.ante = Set.map was (GameState.ante board)
            }

-- CR 614.12 / 608.2f: each member that has moved so far beside the one whose
-- entry loop is running, with where it was: a permanent that entered, or a card
-- that went elsewhere instead (CR 614.6). The scenarios
-- cr-614-12a-echoing-deeps-returned-after-a-dryad-arbor-containment-priest-exiles-may-copy-it
-- and
-- cr-614-12a-echoing-deeps-put-in-beside-a-lotus-vale-nobody-pays-for-is-not-offered-it
-- prove the second.
movedBeside :: GameState.GameState -> Map.Map ObjectId.ObjectId EntryOrigin.EntryOrigin
movedBeside gs =
  let scratch = GameState.scratch gs
      elsewhere oid = maybe False ((/= Zone.Battlefield) . Object.zone) (Game.lookupObject oid gs)
   in Map.filterWithKey (\oid _ -> Set.member oid (Scratch.enteringBeside scratch) || elsewhere oid) (Scratch.enteredFrom scratch)

-- CR 400.7: each object that has already moved beside the one whose entry loop
-- is running, with the id its card had in the zone it left.
cardsMoved :: GameState.GameState -> Map.Map ObjectId.ObjectId ObjectId.ObjectId
cardsMoved gs =
  Map.mapMaybeWithKey (\oid _ -> Game.departedThisTurn oid gs) (movedBeside gs)

-- CR 614.12: the board a replacement row's condition is judged on:
-- boardAsEntering's, and for an entry row boardJudgingEntry's.
boardJudging :: ReplacementEffect.ReplacementEffect card ability effect -> GameState.GameState -> GameState.GameState
boardJudging effect = case effect of
  ReplacementEffect.EntryR _ -> boardJudgingEntry
  _ -> boardAsEntering

-- CR 614.12: the board a condition on an entry is judged on: boardAsEntering's,
-- with the life totals the event began on (Game.lifeAsEntryBegan).
boardJudgingEntry :: GameState.GameState -> GameState.GameState
boardJudgingEntry = Game.lifeAsEntryBegan . boardAsEntering

-- CR 614.12 / 113.6: `base` for a determination made while an entry loop runs.
-- A running loop's subject is materialized but not on the battlefield, so its
-- static abilities apply only to itself: the subject is read live, with every
-- other subject's suppressed, as View.abilitySources suppresses a batch. Every
-- other object is projected over boardAsEntering, so a quantity in ITS
-- characteristics neither counts an entrant nor feels one's static ability:
-- Benalish Marshal entering does not pump Master Biomancer's power, and Llanowar
-- Elves entering is no creature Coat of Arms counts for it. The scenarios
-- master-biomancer-reads-its-power-without-the-entering-creatures-anthem,
-- master-biomancer-reads-its-power-without-counting-the-entering-elf and
-- master-biomancer-reads-its-power-without-counting-the-entering-forest prove
-- it, each beside its control (...-with-an-elf-already-on-the-battlefield,
-- ...-with-a-forest-already-on-the-battlefield).
--
-- `base` is the reader the caller would use outside a loop, which is what this
-- answers there, both sets being empty.
viewAsEntering :: (GameState.GameState -> Count.ViewOf) -> GameState.GameState -> Count.ViewOf
viewAsEntering base gs =
  let scratch = GameState.scratch gs
      subjects = Map.keysSet (Scratch.enteringSubjects scratch)
      board = base (boardAsEntering gs)
      suppressed oid =
        let others = Set.delete oid subjects
         in if Set.null others then gs else gs {GameState.scratch = scratch {Scratch.enteringBeside = Set.union others (Scratch.enteringBeside scratch)}}
   in \oid -> if Set.member oid subjects then base (suppressed oid) oid else board oid

-- gather's body with both ability gates left open. Called twice by gather --
-- once wired shut to build the list the gates read, once with the real answers.
-- `typesSettled` is landTypesSettled, or gatherUngated's looser one.
gatherGiven :: (GameState.GameState -> [Gathered] -> [Gathered]) -> (Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> ObjectId.ObjectId -> Bool) -> ((ObjectId.ObjectId, Natural.Type.Natural) -> Bool) -> (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> GameState.GameState -> [Gathered]
gatherGiven typesSettled stripped waited functioning gs =
  let -- A stored effect carries exactly one modification, and its set is CR
      -- 611.2c's TheseObjects, locked when the effect began -- every writer of
      -- StoredEffects.continuousEffects stores that arm, the CR 611.2c freeze in
      -- frozenStaticParts included.
      --
      -- grantedDefiningParts still splits a devoid or a changeling in two here,
      -- exactly as gatherStatic does for a grant from a static ability: rule
      -- 604.3a denies CDA status to a keyword a resolution hands out, so the
      -- colour or the creature types have to arrive as an ordinary continuous
      -- effect or not at all. CR 613.6 has nothing to hold together across the
      -- two parts even so, which is why both carry no effect key and their own
      -- layer as gLowest: a fixed id set answers the same question at every
      -- layer, so there is no affected-set decision to share.
      --
      -- CR 613.7b timestamps the effect at creation, and both parts take it.
      --
      -- The one stored effect that arrives ALREADY expanded is a lingering static
      -- one, whose parts frozenStaticParts split before handing them over. Its
      -- keyword half is split a second time here, which costs a duplicate part
      -- rather than a wrong answer -- same layer, same timestamp, same set, and
      -- both Colors Replace Set.empty and AddEverySubtype are
      -- idempotent. No board reaches it: Titania's Song is the pool's only
      -- StaticAbility.lingers and it grants neither keyword.
      fromStored eff =
        let one m =
              MkGathered
                { gEffect = Nothing,
                  gSource = ContinuousEffect.source eff,
                  gAffected = ContinuousEffect.affected eff,
                  gLayer = layer m,
                  gLowest = layer m,
                  gTimestamp = ContinuousEffect.timestamp eff,
                  gDefining = False,
                  gCounter = False,
                  gRulesText = False,
                  gOrder = Nothing,
                  gModification = m,
                  gClause = Nothing
                }
         in fmap one (NonEmpty.toList (grantedDefiningParts (ContinuousEffect.modification eff)))
      stored = Foldable.concatMap fromStored (StoredEffects.continuousEffects (GameState.stored gs))
      -- Walked once here rather than once per permanent (textChangesGiven).
      statics = textChangeStaticsGiven functioning bearers gs
      static = Foldable.concatMap (fmap snd . permanentParts statics stripped waited functioning gs) bearers
      -- Those with a static ability of their own or granted: on a board of
      -- vanilla tokens, few.
      bearers = filter (\oid -> not (Foldable.null (View.staticAbilitiesOf oid gs) && Foldable.null (View.grantedStaticAbilitiesOf oid gs))) (View.abilitySources gs)
      -- The parts of the static abilities of `face` that `keeps` admits, for an
      -- object off the battlefield. CR 604.2: one an effect took from the object
      -- (removedFrom) generates none, Anger's under Yixlid Jailer say. The
      -- scenarios projection/cr-613-8b-yixlid-jailer-takes-* and
      -- patriars-humiliation/cr-604-2-* prove it in a graveyard and on the
      -- stack; in the other zones it is a regression fence.
      fromElsewhere oid obj keeps face =
        let partsOf n sa = gatherStatic (functioning oid) oid (Object.timestamp obj) [] (removedFrom stripped waited oid n sa) False n sa
         in Foldable.concatMap (uncurry partsOf) (filter (keeps . snd) (zip [0 :: Natural.Type.Natural ..] (Face.staticAbilities face)))
      fromCommandZone commandId = case Game.lookupObject commandId gs of
        Nothing -> []
        Just commandObj -> case View.abilityFaceOf commandId commandObj gs of
          Nothing -> []
          Just face ->
            -- TWO of CR 113.6's exceptions meet in this zone, and `keeps` is the
            -- fromGraveyardCard split that keeps them apart -- an ability that
            -- STATES its zones is judged by rule 113.6b alone, and only an ability
            -- that states none falls back on the object's own rule.
            --
            -- CR 113.6p is that fallback: an emblem's abilities function here (CR
            -- 114.4), sharing the emblem's timestamp (CR 613.7a), and CR 313.4 / CR
            -- 902.7 put a face-up vanguard card's on the same terms. The test is
            -- needed rather than optional -- neither prints a zone clause, rule
            -- 313.4 being the rulebook's statement and not the card's, so the
            -- empty-set default alone would admit the printed statics of a
            -- COMMANDER sitting in the same zone, which CR 113.6's own default
            -- leaves functioning on the battlefield.
            --
            -- CR 113.6b is the other limb, and it does NOT care what the object is:
            -- Grist, the Hunger Tide's "as long as Grist isn't on the battlefield,
            -- it's a 1/1 Insect creature" arrives as a stated set holding this zone
            -- (CR 113.6c's negative form, exactly as fromGraveyardCard's comment
            -- describes), and a Grist that is somebody's commander is a 1/1 Insect
            -- in the command zone. data/scenarios/commander's Grist scenario
            -- proves the stated limb, and its Walls pair the unstated one.
            let keeps sa =
                  if Set.null (StaticAbility.functionsFrom sa)
                    then Vanguard.functionsFromCommandZone commandId gs
                    else statesZone Zone.Command sa
             in fromElsewhere commandId commandObj keeps face
      inCommand = Foldable.concatMap fromCommandZone (Set.toList (GameState.command gs))
      fromSpell spellId = case Game.lookupObject spellId gs of
        Nothing -> []
        Just spellObj -> case View.abilityFaceOf spellId spellObj gs of
          Nothing -> []
          Just face ->
            -- CR 604.2's second limb and CR 113.6: an instant's or sorcery's
            -- abilities function while it is on the stack. Read off the CARD
            -- TYPES, a classification rather than an identity. That read is the
            -- DEFAULT, which CR 113.6b's stated set overrides in both
            -- directions: a permanent spell's statics are not gathered here
            -- unless the ability names the stack -- Grist, the Hunger Tide's CR
            -- 113.6c clause names every zone but the battlefield, so a Grist
            -- SPELL is a creature spell -- and an instant's are dropped where it
            -- names some other zone (Viral Spawning). The other exceptions that
            -- reach the stack (CR 113.6d/e/g) are asked elsewhere. CR 613.7a:
            -- the effect shares the stack object's timestamp.
            let isSpellStatic = not (Set.null (Set.intersection spellStaticTypes (TypeLine.types (Face.typeLine face))))
                keeps sa =
                  if Set.null (StaticAbility.functionsFrom sa)
                    then isSpellStatic
                    else statesZone Zone.Stack sa
             in fromElsewhere spellId spellObj keeps face
      spells = Foldable.concatMap fromSpell (Game.allStacks gs)
      fromGraveyardCard cardId = case Game.lookupObject cardId gs of
        Nothing -> []
        Just cardObj | not (mayBearStatic gs cardObj) -> []
        Just cardObj -> case View.abilityFaceOf cardId cardObj gs of
          Nothing -> []
          Just face ->
            -- CR 113.6f: an ability that restricts or modifies which zones its
            -- object can be cast from functions everywhere -- Viral Spawning's
            -- granted flashback (rule 702.34a) is one. WHICH abilities qualify
            -- is asked of rule 702 through Keyword.permissionsFor, a
            -- classification rather than an identity. The ability face's COPIABLE
            -- type line answers rule 702.34a's instant-or-sorcery clause, since
            -- reading it off the projection this walk is building would be
            -- circular. CR 613.7a: the effect shares the card's own timestamp.
            --
            -- CR 113.6b takes precedence where an ability states its zones,
            -- CR 113.6f's classification decides where it does not, and the two
            -- meet on Viral Spawning: its Corrupted ability grants flashback AND
            -- names the graveyard, so it is kept here and dropped by `fromSpell`
            -- above rather than gathered twice.
            --
            -- CR 113.6c's negative form arrives here as a stated set holding
            -- the graveyard, so Grist, the Hunger Tide is kept by the second
            -- limb rather than by CR 113.6f's classification.
            fromElsewhere cardId cardObj (functionsInGraveyard face) face
      graveyards = Foldable.concatMap fromGraveyardCard (graveyardCards gs)
      -- CR 113.6b/c: the three zones no default in CR 113.6 ever reaches -- the
      -- two HIDDEN ones (CR 400.2) and exile, whose being public buys it no
      -- default. A card in a hand, a library or exile has its abilities function
      -- only where CR 113.6b's stated set says so. So this arm asks `statesZone`
      -- rather than `functionsFromZone`: an ability that states no zone must NOT
      -- be gathered here, or every creature card in a library would start pumping
      -- the board from inside it. CR 613.7a: the effect shares the card's own
      -- timestamp.
      --
      -- CR 113.6f's classification gets no limb here, where fromGraveyardCard
      -- above has one: Keyword.permissionsFor turns a keyword only into
      -- CastingPermission.CastFrom, so a keyword rule 702 turns into a
      -- permission to cast an object from somewhere can only ever name the
      -- GRAVEYARD, and a limb
      -- asking castZoneKeyword in any of these three zones could not answer
      -- True.
      --
      -- CR 406.3a leaves a card exiled face down with no characteristics at all,
      -- so it carries no ability to function. Object.exiledFaceDown is CR
      -- 406.3's status, distinct from CR 110.5's face-down permanent, and is
      -- False on every card in a hand or a library.
      --
      -- Walked on EVERY projection, once per card in every hand, every library
      -- and exile, so what the walk costs per card is the whole of what it costs:
      -- mayStateZone below settles the common card without building a face, and
      -- Game.faceOfObject takes one lookup where the chain through Game.faceOf
      -- took three. Not implemented: nothing asserts what that walk costs per
      -- card -- a per-library-card ceiling held both until measuring bytes was
      -- judged too compiler-specific to keep (gap #578). See #1935, which
      -- measured the walk at 26% of the suite before them.
      stateable = stateableIn gs
      stating = staticStating gs
      fromStatingCard zone printings cardId = case Game.lookupObject cardId gs of
        Nothing -> []
        Just cardObj | Object.exiledFaceDown cardObj -> []
        Just cardObj | not (mayStateZone printings cardObj) -> []
        Just cardObj -> case View.abilityFaceOf cardId cardObj gs of
          Nothing -> []
          Just face -> fromElsewhere cardId cardObj (statesZone zone) face
      hands = foldStatingCards stateable GameState.hand (stating Zone.Hand) (fromStatingCard Zone.Hand) gs
      libraries = foldStatingCards stateable GameState.library (stating Zone.Library) (fromStatingCard Zone.Library) gs
      -- Grist, the Hunger Tide's CR 113.6c clause names every zone but the
      -- battlefield, so a Grist card in exile is a 1/1 Insect creature card --
      -- Parun.ProjectionSpec's "CR 113.6c a Grist card in exile is a creature card
      -- Bioplasm's attack trigger reads" proves it.
      exiles = Foldable.concatMap (fromStatingCard Zone.Exile (stating Zone.Exile)) (Set.toList (GameState.exile gs))
      counters = counterGathered gs
      designations = designationGathered gs
      bestows = bestowGathered gs
      castGrants = castGrantGathered gs
      encodings = encodedGathered gs
      stickers = stickerGathered gs
   in withStaticGrants typesSettled stripped waited functioning gs (stored <> static <> inCommand <> spells <> graveyards <> hands <> libraries <> exiles <> counters <> designations <> bestows <> castGrants <> encodings <> stickers)

-- CR 613.1f / 113.7: `base` with the effects of the static abilities that other
-- static abilities grant appended -- Rune of Flight's "Equipped creature has
-- flying" on the Equipment it enchants. Only the layer fold knows who such a
-- grant reaches, so the fold records each one on the receiver
-- (PC.grantedStaticAbilities) and this reads the record back off each
-- candidate's projection through layer 6, where every grant has applied.
--
-- The granted ability is the RECEIVER's (CR 113.7): its source, and so its "this
-- creature", its "equipped creature" and its "you" (CR 109.5), is the object it
-- was granted to. CR 613.7a: its effect takes the receiver's timestamp or the
-- grant's, whichever is later, and follows the receiver's own abilities in the
-- list, which keeps the relative order the rule asks for when the receiver gets
-- a new timestamp. CR 612.3: no text change reaches it. CR 613.1f's removal is
-- the fold's own: a later removal empties the record (applyModification's
-- LoseAllAbilities arm), so nothing is stripped here.
--
-- A granted ability's effect can reach layers 1-6 and so move who a grant
-- reaches, or what the fold records, so the read is repeated against the
-- widened list until it settles. When nothing granted applies before layer 7,
-- the first read is already exact and the list is returned after one round.
-- The re-read is a regression fence rather than a proved behaviour: no card in
-- data/cards/ grants an ability whose effect moves a grant, so returning after
-- the first round leaves the suite green. A cycle that never settles stops
-- after staticGrantRounds.
--
-- Parun.ProjectionSpec's StaticGrantedStatic group proves the grant and its
-- timestamp through Rune of Flight and Armed with Proof, and the receiver's
-- "you" through Sedge Sliver.
--
-- CR 612.6 is read back the same way: a full-text effect writes the top card's
-- static abilities into the receiver's record (fullTextFrom), which only the
-- fold can answer, since the static ability generating it carries a condition
-- the fold judges. They are the receiver's rules text rather than a grant, so
-- they take its own timestamp (CR 613.7a), go before its granted ones in the
-- index, and answer to CR 613.1f's and CR 305.7's removals as a printed ability
-- does (removedFrom, landTypesSettled) -- a regression fence: no test takes one away. The fold
-- has already applied CR 612.1's word swaps to them, so none is applied here. The generating ability itself goes on being
-- gathered off the copiable values though its text is gone, which is CR 613.6.
-- Parun.ProjectionSpec's "CR 612.6 the Shapeshifter as Lord of Atlantis pumps
-- the other Merfolk" proves it.
withStaticGrants :: (GameState.GameState -> [Gathered] -> [Gathered]) -> (Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> ObjectId.ObjectId -> Bool) -> ((ObjectId.ObjectId, Natural.Type.Natural) -> Bool) -> (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> GameState.GameState -> [Gathered] -> [Gathered]
withStaticGrants typesSettled stripped waited functioning gs base =
  let -- A stored grant's set is fixed (CR 611.2c), and permanentParts has
      -- already gathered its effect through View.grantedStaticAbilitiesOf.
      readsBack c = case (gModification c, gAffected c) of
        (Modification.HasFullText _, _) -> True
        (_, Affected.TheseObjects _) -> False
        (Modification.GainAbility (GrantedAbility.Static _), _) -> True
        _ -> False
      receivedGiven cands =
        let forObject = projectWith (<= Layer.Ability) cands
            -- CR 113.6: a permanent's static ability functions only on the
            -- battlefield unless it states otherwise, and every such grant in
            -- data/cards/ reaches permanents, so the battlefield bounds the
            -- candidates.
            reachable = Set.intersection (GameState.battlefield gs) (foldMap (\c -> candidatesFor (gAffected c) gs) (filter readsBack cands))
            -- CR 702.161a: a keyword the full text brought mints its static
            -- ability as staticAbilitiesOf mints a printed one, off the keywords
            -- as layer 3 left them.
            record pc =
              ( if PC.hasFullText pc then PC.staticAbilities pc <> Keyword.mintedStaticAbilitiesOf (Map.keysSet (PC.textChangedKeywords pc)) else [],
                PC.grantedStaticAbilities pc
              )
         in Map.filter (\(text, granted) -> not (Foldable.null text && Foldable.null granted)) (Map.fromSet (\oid -> record (forObject oid gs)) reachable)
      partsOf received = Foldable.concatMap (uncurry partsFor) (Map.toList received)
      -- Indexed after the printed and the stored-grant lists permanentParts
      -- indexes, so CR 613.6's decision memo key names one ability.
      partsFor oid (text, abilities) = case Game.lookupObject oid gs of
        Nothing -> []
        Just obj ->
          let offset = List.genericLength (View.staticAbilitiesOf oid gs) + List.genericLength (View.grantedStaticAbilitiesOf oid gs) :: Natural.Type.Natural
              fromText n sa =
                if View.functionsFromZone Zone.Battlefield sa
                  then gatherStatic (functioning oid) oid (View.staticTimestampOf oid obj gs) [] (removedFrom stripped waited oid n sa) True n sa
                  else []
              one n (stamp, sa) =
                if View.functionsFromZone Zone.Battlefield sa
                  then gatherStatic (functioning oid) oid (max (Object.timestamp obj) stamp) [] (const False) False n (asGranted sa)
                  else []
           in Foldable.concat (zipWith fromText [offset ..] text) <> Foldable.concat (zipWith one [offset + List.genericLength text ..] abilities)
      settledBase = typesSettled gs base
      settle rounds received =
        let granted = partsOf received
            cands = typesSettled gs (base <> granted)
         in if rounds <= (0 :: Natural.Type.Natural) || Foldable.all (\c -> gLayer c > Layer.Ability) granted
              then cands
              else
                let received' = receivedGiven cands
                 in if received' == received then cands else settle (rounds - 1) received'
   in if Foldable.any readsBack base then settle staticGrantRounds (receivedGiven settledBase) else settledBase

-- withStaticGrants' bound on re-reading who a static grant reaches.
staticGrantRounds :: Natural.Type.Natural
staticGrantRounds = 8

-- CR 113.6b's stated set, without the empty-set default that
-- functionsFromZone folds in: does this ability SAY it functions from `zone`?
-- The question the two hidden zones and exile take, where "states no zone" has
-- to mean "not here" rather than "wherever the caller is looking".
statesZone :: Zone.Zone -> StaticAbility.StaticAbility card -> Bool
statesZone zone = Set.member zone . StaticAbility.functionsFrom

-- A zone-stating question asked of an object's CARD rather than of the face it
-- is showing: could any face this object might be showing answer `states`?
-- `staticStating` asks it of the static abilities, `rowStating` of the
-- printed replacement rows, and Parun.Engine.Event.Trigger of the triggered
-- abilities (CR 113.6b throughout).
--
-- A SUPERSET, and that is the whole of its correctness argument. Every face an
-- object shows is one of its card's faces (CR 709.3b, CR 712.6a, CR 716.4) or a
-- merge of several (CR 709.4's combined view, CR 709.5's subtracted one), and
-- Card.merge2 builds a merge out of the halves' own fields -- so no shown face
-- carries an ability that no printed face carries. A True answer decides
-- nothing; a False answer means the exact test below cannot keep anything.
--
-- Here because it is CHEAP where the exact test is not: a field read and a set
-- membership, against BUILDING the face the object shows --
-- Game.resolveFaceFor's layout case, a NonEmpty, and Card.foldSplit's merge.
-- gatherGiven's stating walks read it once per card in every hand, every
-- library and exile on every projection, so that difference is the walk; see
-- #1935. The fold over the printed faces is KnownPrintings.fromMap's, once per
-- printing a game learns, so a walk binds its set once and asks it
-- of every card; on a board where no printing states the zone the set is empty
-- and the question costs nothing (#6465).
--
-- A FACE-DOWN object is one case it cannot narrow, and it does not try: CR
-- 708.2's substituted face comes from the ability that turned the object down
-- rather than from its card, so this answers True and leaves the work to the
-- exact test in gatherGiven. An object carrying a COPY STAMP is the other: its
-- abilities are the stamp's (abilityFaceOf), which no printed face bounds.
mayStateZone :: Set.Set PrintingId.PrintingId -> Object.Object -> Bool
mayStateZone stating obj = case Object.facing obj of
  Facing.FaceDown _ -> True
  -- The printing read only where some printing states the zone, so the
  -- common empty set costs no printing lookup (#9687).
  Facing.FaceUp -> (not (Set.null stating) && maybe False (\x -> Set.member x stating) (Game.printingIdOfSource (Object.source obj))) || Maybe.isJust (Game.copyStampOf obj)

-- mayStateZone's question of any static ability at all, whatever zone it
-- functions from: a graveyard's cards, which may state none (CR 113.6f).
mayBearStatic :: GameState.GameState -> Object.Object -> Bool
mayBearStatic gs = mayStateZone (KnownPrintings.withStatics (Bookkeeping.printings (GameState.bookkeeping gs)))

-- The printings any of whose faces states a zone, by `stated`: mayStateZone's
-- sets. Game.printingIdOfSource names the printing Game.cardOfSource reads, so
-- a member is exactly a card whose printed faces could state the zone.
statingPrintings :: (KnownPrintings.KnownPrintings -> Map.Map Zone.Zone (Set.Set PrintingId.PrintingId)) -> GameState.GameState -> Zone.Zone -> Set.Set PrintingId.PrintingId
statingPrintings stated gs zone = Map.findWithDefault Set.empty zone (stated (Bookkeeping.printings (GameState.bookkeeping gs)))

-- The printings with a static ability stating a zone: mayStateZone's sets for
-- the static walks.
staticStating :: GameState.GameState -> Zone.Zone -> Set.Set PrintingId.PrintingId
staticStating = statingPrintings KnownPrintings.staticsStating

-- Fold over every card in one per-player zone, across every player, WITHOUT
-- materializing the ids: gatherGiven walks the two hidden zones on every
-- projection, and a list of every card in every library allocated and thrown
-- away each time is the other half of what #1935 measured. anyZoneCard below is
-- the `any` companion, which short-circuits and so cannot go through a Monoid.
foldZoneCards :: (Monoid m) => (GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> (ObjectId.ObjectId -> m) -> GameState.GameState -> m
foldZoneCards field f = foldMap (foldMap f) . field

anyZoneCard :: (GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> (ObjectId.ObjectId -> Bool) -> GameState.GameState -> Bool
anyZoneCard field p = Foldable.any (Foldable.any p) . field

-- Does any object in the game pass mayStateZone for a stating set? A
-- hidden-zone walk keeping only such cards answers nothing where none does,
-- and one fold over the object map costs less than a lookup per card in every
-- hand and library (#9687). Partially applied once per walk: the empty set,
-- which almost every board has for every zone, asks one fold shared by all.
stateableIn :: GameState.GameState -> Set.Set PrintingId.PrintingId -> Bool
stateableIn gs =
  let objects = GameState.objects gs
      unstated = Foldable.any (mayStateZone Set.empty) objects
   in \stating -> if Set.null stating then unstated else Foldable.any (mayStateZone stating) objects

-- foldZoneCards for an `f` answering mempty of every card failing
-- mayStateZone `stating`, skipped where no object passes it (`stateable`,
-- stateableIn's).
foldStatingCards :: (Monoid m) => (Set.Set PrintingId.PrintingId -> Bool) -> (GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> Set.Set PrintingId.PrintingId -> (Set.Set PrintingId.PrintingId -> ObjectId.ObjectId -> m) -> GameState.GameState -> m
foldStatingCards stateable field stating f gs = if stateable stating then foldZoneCards field (f stating) gs else mempty

-- anyZoneCard for a `p` answering False of every card failing mayStateZone
-- `stating`, foldStatingCards' companion.
anyStatingCard :: (Set.Set PrintingId.PrintingId -> Bool) -> (GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> Set.Set PrintingId.PrintingId -> (Set.Set PrintingId.PrintingId -> ObjectId.ObjectId -> Bool) -> GameState.GameState -> Bool
anyStatingCard stateable field stating p gs = stateable stating && anyZoneCard field (p stating) gs

-- Every card in every graveyard.
graveyardCards :: GameState.GameState -> [ObjectId.ObjectId]
graveyardCards = foldMap (Foldable.foldr (:) []) . Map.elems . GameState.graveyard

-- CR 113.6f's classification, one keyword at a time: does rule 702 turn this
-- keyword into a permission to cast the object it is on from somewhere? The face
-- supplies rule 702.34a's card types, which is what makes flashback on a
-- creature card grant nothing.
castZoneKeyword :: Face.Face card -> Keyword.Type.Keyword -> Bool
castZoneKeyword face keyword = not (Foldable.null (Keyword.permissionsFor (TypeLine.types (Face.typeLine face)) keyword))

-- CR 113.6b / 113.6f: does this static of `face` function while its card is in a
-- graveyard? A stated set decides alone; an unstated one functions there only
-- if it grants a keyword castZoneKeyword classifies. gatherGiven's
-- fromGraveyardCard gathers exactly these, and Cast.unpermittedWhereItLies
-- rules out a card printing none of them.
functionsInGraveyard :: Face.Face Card.Type.Card -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
functionsInGraveyard face sa =
  if Set.null (StaticAbility.functionsFrom sa)
    then Foldable.any (grantsKeywordWhere (castZoneKeyword face)) (StaticAbility.modifications sa)
    else statesZone Zone.Graveyard sa

-- CR 113.6's first sentence: the card types whose object has its abilities
-- function on the stack rather than on the battlefield.
spellStaticTypes :: Set.Set CardType.CardType
spellStaticTypes = Set.fromList [CardType.Instant, CardType.Sorcery]

-- ONE battlefield permanent's static-ability parts, each tagged with the index
-- of the ability it came from -- gatherStatic's `n`, the key half of CR 613.6's
-- decision memo.
--
-- `stripped name keep` is CR 613.1f's answer for the permanent's ability
-- carrying `name`, counting only the removers `keep` admits
-- (abilitiesRemovedBy): every one for a printed ability, and for a granted one
-- only those applied after the grant.
permanentParts :: [Gathered] -> (Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> ObjectId.ObjectId -> Bool) -> ((ObjectId.ObjectId, Natural.Type.Natural) -> Bool) -> (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> GameState.GameState -> ObjectId.ObjectId -> [(Natural.Type.Natural, Gathered)]
permanentParts statics stripped waited functioning gs permId =
  let printedParts printed permObj =
        let -- CR 612: rewrite each static ability's subtype words by the text
            -- changes the text box THIS source carries has taken, before its
            -- effect is folded on.
            changes = textChangesGiven statics permId gs
            -- CR 613.1f's layer-6 removal, asked of ONE ability at CR 613.6's
            -- decision point rather than of the permanent as a whole. It spares
            -- an ability whose effect had ALREADY started applying when the
            -- remover did: rule 613.6 keeps such an effect applying even though
            -- the ability generating it is gone. CR 305.7's strip is asked of
            -- the whole gathered list instead (landTypesSettled).
            --
            -- An unnamed ability asks only whether a wipe reached the permanent,
            -- one answer per permanent shared by all of them; a named one asks
            -- again, counting a removal of its name too.
            wiped = stripped Nothing (const True) permId
            removed n sa lowest =
              (removalReaches sa lowest && maybe wiped (\nm -> stripped (Just nm) (const True) permId) (StaticAbility.name sa))
                || (waitsOnRemoval sa lowest && waited (permId, n))
            -- Bound here, OUTSIDE the zipWith, so every ability shares it.
            ts = View.staticTimestampOf permId permObj gs
            partsOf n sa = gatherStatic (functioning permId) permId ts changes (removed n sa) True n sa
            -- CR 113.6b, applied WITHOUT disturbing the index: `n` is the key
            -- half of CR 613.6's decision memo and Parun.Engine.Event's
            -- departure handover indexes the SAME list by it, so an ability
            -- this rule drops must leave a hole rather than shift its
            -- neighbours up. That handover reads staticAbilitiesOf too, and
            -- it must: the moment the two walks index different lists, `n`
            -- means two different things and the join is silently wrong.
            tagged n sa = if View.functionsFromZone Zone.Battlefield sa then fmap ((,) n) (partsOf n sa) else []
         in Foldable.concat (zipWith tagged [0 ..] printed)
   in case Game.lookupObject permId gs of
        Nothing -> []
        Just permObj ->
          let printed = View.staticAbilitiesOf permId gs
              -- CR 613.1f / 113.3d: a static ability a stored grant gave this
              -- permanent generates its effect from HERE, so "this creature" in it
              -- is this permanent (CR 113.7). Indexed after the printed list, so
              -- no printed ability's `n` moves.
              --
              -- CR 613.7a's timestamp: the permanent's or the grant's, whichever
              -- is later, a regression fence: no test orders a granted static
              -- against another effect in its layer. CR 612.3: no text
              -- change reaches it, so no word pairs. CR 613.1f in timestamp order:
              -- only a removal applied AFTER the grant takes it away.
              --
              -- Not gRulesText: a land-subtype setter does not
              -- remove an ability another effect granted. Parun.KeywordTriggerSpec's Backup group proves the grant
              -- and the Blood Moon case through Streetwise Negotiator, and
              -- data/scenarios/keyword-trigger/'s CR 613.1f cases the removal order.
              granted n (grantTs, sa) =
                let removedAfter lowest =
                      (removalReaches sa lowest && stripped (StaticAbility.name sa) ((> grantTs) . gTimestamp) permId)
                        || (waitsOnRemoval sa lowest && waited (permId, n))
                 in if View.functionsFromZone Zone.Battlefield sa
                      then fmap ((,) n) (gatherStatic (functioning permId) permId (max (Object.timestamp permObj) grantTs) [] removedAfter False n (asGranted sa))
                      else []
              grantedParts = Foldable.concat (zipWith granted [List.genericLength printed ..] (View.grantedStaticAbilitiesOf permId gs))
           in printedParts printed permObj <> grantedParts

-- CR 611.2c's freeze, by analogy over a static ability's effect
-- (docs/decisions/whether-a-lingering-static-effects-set-is-fixed-as-its-permanent-leaves.md):
-- the parts `src`'s own static abilities are generating RIGHT NOW, each with
-- the index of the ability it belongs to, the timestamp CR 613.7a gave it, and
-- its affected set resolved to the concrete objects it names at this instant.
--
-- The one reader is Parun.Engine.Event.Leave.lingeringHandover, where an effect that
-- outlives its own permanent (StaticAbility.lingers) becomes a STORED one whose set is
-- fixed, by that analogy. Never called for an ordinary ability, whose set goes on
-- being re-derived every projection (CR 613.5).
--
-- The set is asked ONCE PER ABILITY and copied onto each of its parts (CR
-- 613.6), which is what lets the caller store them as separate
-- single-modification effects without the split being observable.
frozenStaticParts :: ObjectId.ObjectId -> GameState.GameState -> [(Natural.Type.Natural, Timestamp.Timestamp, Rewrite.Modification, Set.Set ObjectId.ObjectId)]
frozenStaticParts src gs =
  let cands = gather gs
      -- The parts of `src`'s own printed and stored-grant abilities, which
      -- permanentParts indexes first; a static ability's grant comes after.
      ownCount = List.genericLength (View.staticAbilitiesOf src gs) + List.genericLength (View.grantedStaticAbilitiesOf src gs) :: Natural.Type.Natural
      parts = do
        c <- cands
        Just (o, n) <- [gEffect c]
        Monad.guard (o == src && n < ownCount)
        pure (n, c)
      grants = View.controlGrants gs
      applies c oid =
        let lyr = gLowest c
            partial = projectUpTo lyr cands oid gs
            decided = decisionsUpTo lyr cands oid gs
         in case gEffect c >>= (\x -> Map.lookup x decided) of
              Just answer -> answer
              Nothing -> affectsWith grants (viewUpToGiven grants lyr cands gs) (gSource c) oid (gAffected c) partial gs
      -- One entry per ability rather than per part: the parts of an ability
      -- agree on both gAffected and gLowest, so whichever one Map.fromList keeps
      -- asks the same question. Lazy, so only the retained thunk is forced.
      byAbility = Map.fromList (fmap (\(n, c) -> (n, Set.filter (applies c) (candidatesFor (gAffected c) gs))) parts)
   in -- `parts` order, which is the card's PRINTED order and load-bearing once
      -- these become separate stored effects: the fold applies same-layer parts
      -- sharing one timestamp in list order.
      fmap (\(n, c) -> (n, gTimestamp c, gModification c, Map.findWithDefault Set.empty n byAbility)) parts

-- The objects an affected set could possibly name, so freezing one need not
-- project every object in the game. Battlefield-scoped for every arm the
-- battlefield bounds, and the whole pool for MatchingAnywhere.
candidatesFor :: Affected.Affected -> GameState.GameState -> Set.Set ObjectId.ObjectId
candidatesFor a gs = case a of
  Affected.Matching _ -> GameState.battlefield gs
  Affected.Attached -> GameState.battlefield gs
  Affected.AttachedPlayerControls _ -> GameState.battlefield gs
  Affected.MatchingAnywhere _ -> Map.keysSet (GameState.objects gs)
  -- Every object the battlefield does NOT hold, which is the arm's own gate.
  Affected.MatchingOffBattlefield {} -> Set.difference (Map.keysSet (GameState.objects gs)) (GameState.battlefield gs)
  -- Already fixed (CR 611.2c), so freezing it is the identity. Returned rather
  -- than special-cased away, so the caller has one shape to filter.
  Affected.TheseObjects s -> s
  -- Names nothing on any board (affectsWith): the stored rider carries its own
  -- fixed set instead.
  Affected.PlayedThisWay _ -> Set.empty

-- CR 613.1f, hoisted over the whole game: "were THIS object's abilities removed
-- by the time layer 6 finished?", as one predicate. For a caller OUTSIDE the
-- layer machine that must ask it once per battlefield permanent
-- (Parun.Engine.PlayerEffect.applying, for CR 604.2's "and has the ability"), so
-- the candidate list is built once per read rather than once per permanent.
--
-- The list is gathered with the layer-6 gate OFF, which is what the gate itself
-- reads, and why this needs an extra pass rather than a fixpoint: deciding
-- whether a source's abilities were removed means projecting it no higher than
-- layer 6, and such a projection cannot see the layer-7 parts the gate drops.
--
-- Well-founded because nothing reachable from here reads a player effect back --
-- the module graph enforces it, since Projection does not import
-- Parun.Engine.PlayerEffect. (It does import Parun.Types.PlayerEffect, for
-- rewritePlayerEffect's text swap, which reads nothing back.)
--
-- The "as long as" gate (CR 611.3a) IS asked, unlike inside gather: this reader
-- is outside the fold, so it answers the gate against the seed list the way
-- gather does rather than wiring it open.
abilityRemoval :: GameState.GameState -> ObjectId.ObjectId -> Bool
abilityRemoval gs = namedAbilityRemoval gs Nothing

-- abilityRemoval asked of ONE ability carrying `name`: a wipe removes it, and so
-- does a CR 613.1f removal of that name. For the rule and player abilities that
-- carry a name (Parun.Engine.RuleAbilities.nameOf,
-- PlayerStaticAbility.name, ActivationProhibition.name); Nothing answers as
-- abilityRemoval does. Parun.ActivateSpec's Synthetic Grounded Sentry and
-- Synthetic Hushed Warden groups prove it.
namedAbilityRemoval :: GameState.GameState -> Maybe AbilityName.AbilityName -> ObjectId.ObjectId -> Bool
namedAbilityRemoval gs =
  let (gated, applied, reached) = removalsReaching gs
   in -- Almost every board has no ability-removing effect, and then no projection
      -- is spent on the question.
      \name ->
        if reached name
          then abilitiesRemovedBy name applied gated gs
          else const False

-- gather's candidate list with the "as long as" gate (CR 611.3a) asked and CR
-- 613.1f's layer-6 gate left open (gatedFrom), with which of its parts are not
-- a removal that waited (removerWaits): what the two outside-the-fold removal
-- readers count. The layer-6 gate stays open for abilityRemoval's stated
-- reason; CR 305.7's post-layer-4 gate stays open beside it, this list being
-- what such a gate would have to project against. The "as long as" gate is
-- answered against the seed list, well-founded for gather's reason, since the
-- seed is built with every gate open.
--
-- With no remover in the seed there is none in the gated list, which the gate
-- only narrows, so the readers get an empty list and no clause is settled:
-- otherwise every permanent with a player ability (Erebos, God of the Dead)
-- would settle the whole board's clauses for PlayerEffect.printedRows.
removalsApplied :: GameState.GameState -> ([Gathered], Gathered -> Bool)
removalsApplied gs =
  let ungated = gatherUngated gs
   in if Foldable.any (removesAbilities . gModification) ungated
        then
          let gated = gatedFrom (conditionHolds ungated gs) ungated gs
           in (gated, notWaited (removerWaits gated gs))
        else ([], const True)

-- removalsApplied, and whether any of those removals could take an ability
-- carrying `name`: a wipe takes every one, a removal of a name that name's.
removalsReaching :: GameState.GameState -> ([Gathered], Gathered -> Bool, Maybe AbilityName.AbilityName -> Bool)
removalsReaching gs =
  let (gated, applied) = removalsApplied gs
      wiped = Foldable.any (\c -> wipesAbilities (gModification c) && applied c) gated
      named =
        Set.fromList
          ( do
              c <- gated
              Monad.guard (applied c)
              Modification.LoseNamedAbility n <- [gModification c]
              pure n
          )
   in (gated, applied, \name -> wiped || maybe False (\x -> Set.member x named) name)

-- removalsApplied's gated list given gather's seed list and its "as long as"
-- gate, so gather's own strip gate reads the list the outside-the-fold readers
-- do, sharing the seed and the gate's answers with gather.
gatedFrom :: (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> [Gathered] -> GameState.GameState -> [Gathered]
gatedFrom functioning ungated gs =
  if anyConditional ungated
    then gatherGiven landTypesSettled (\_ _ _ -> False) (const False) functioning gs
    else ungated

-- abilityRemoval asked AT A TIMESTAMP: "were this object's abilities removed by a
-- removal applied AFTER `ts`?" -- CR 613.1f's question ordered by CR 613.7. A
-- layer-6 grant is wiped only by a removal with a LATER timestamp than its own;
-- one with an earlier timestamp has already applied by the time the grant lands,
-- and the grant survives it (CR 613.9's first Example). For the reader holding a
-- layer-6 grant OUTSIDE the layer fold: rule 701.60c's "this creature can't
-- block" in Parun.Engine.CombatRestriction.
--
-- STRICTLY after. Two objects never share a timestamp, so CR 613.7m's APNAP
-- tie-break has nothing to decide here.
--
-- A REGRESSION FENCE rather than proved behaviour: no board in the pool arranges
-- a Designation.Suspected permanent holding a layer-6 grant with a later
-- timestamp than the removal on top of a conditional remover, so mutating this
-- gate away leaves the suite green -- the sibling above is where the same change
-- is proved.
abilityRemovalAfter :: GameState.GameState -> Timestamp.Timestamp -> ObjectId.ObjectId -> Bool
abilityRemovalAfter gs = namedAbilityRemovalAfter gs Nothing

-- abilityRemovalAfter asked of ONE ability carrying `name`, as
-- namedAbilityRemoval asks abilityRemoval's question.
namedAbilityRemovalAfter :: GameState.GameState -> Maybe AbilityName.AbilityName -> Timestamp.Timestamp -> ObjectId.ObjectId -> Bool
namedAbilityRemovalAfter gs =
  let (gated, applied, reached) = removalsReaching gs
   in \name ->
        if reached name
          then \ts -> abilitiesRemovedBy name (\c -> gTimestamp c > ts && applied c) gated gs
          else \_ _ -> False

-- CR 613.11 / 613.1f: the rule abilities layer-6 grants give `oid`, which each
-- of the sixteen gatherers (Parun.Engine.CombatRestriction and its siblings)
-- reads next to the object's own (ruleAbilitiesOf): a stored grant's (Chomping
-- Kavu's backup), and a static ability's, which the fold recorded on the
-- receiver (Zurgo, Thunder's Decree) and only a whole-board projection reads
-- back. An ability sticker's too (CR 123.7), read off the object it is on at
-- the sticker's timestamp (CR 613.7k), as View.grantedStaticAbilitiesOf reads
-- one; Parun.StickerSpec's "CR 123.7/509.1c Mystic Doom Sandwich's sticker"
-- proves it. Hoisted over the whole game like abilityRemoval.
--
-- CR 613.1f's removal is asked in CR 613.7 timestamp order: only a removal
-- later than the grant takes it (abilityRemovalAfter). Three gates a printed row
-- passes are not asked: CR 305.7's strip "doesn't remove any abilities that were
-- granted to the land by other effects", CR 612.3 keeps a text change affecting
-- the host out of a granted ability, and it is read off `oid` itself rather
-- than Game.textBoxOn, for grantedStaticAbilitiesOf's reason.
-- data/scenarios/keyword-trigger/'s CR 613.1f cases prove the removal order and
-- Parun.KeywordTriggerSpec's Backup group the CR 305.7 exemption, through the
-- combat restriction; the other thirteen families
-- are regression fences, no printing with backup granting one.
grantedRuleAbilities :: GameState.GameState -> ObjectId.ObjectId -> RuleAbilities.RuleAbilities
grantedRuleAbilities gs =
  let grant eff = case (ContinuousEffect.modification eff, ContinuousEffect.affected eff) of
        (Modification.GainAbility (GrantedAbility.Rules rules), Affected.TheseObjects holders) -> Just (ContinuousEffect.timestamp eff, holders, rules)
        _ -> Nothing
      grants = List.sortOn (\(ts, _, _) -> ts) (Maybe.mapMaybe grant (StoredEffects.continuousEffects (GameState.stored gs)))
      removedAfter = namedAbilityRemovalAfter gs
      -- Each row asked by its own name, so a CR 613.1f removal naming one
      -- takes that one alone. A regression fence: no card in data/cards/ both
      -- grants a named rule ability by resolution and removes it.
      heldBy oid (ts, holders, rules) =
        if Set.member oid holders then RuleAbilities.Engine.keepNamed (\name -> not (removedAfter name ts oid)) rules else mempty
      stored = if Foldable.null grants then const mempty else \oid -> foldMap (heldBy oid) grants
      -- CR 123.7 / 613.7k: an ability sticker's, at the sticker's timestamp;
      -- its set is the object it is on, as fixed as a stored grant's.
      stickered oid = case Game.lookupObject oid gs of
        Just obj
          | not (Seq.null (Object.stickers obj)) ->
              mconcat
                ( do
                    placement <- Foldable.toList (Object.stickers obj)
                    Just (StickerContent.Ability sticker) <- [Game.stickerContent (StickerPlacement.sticker placement) gs]
                    GrantedAbility.Rules rules <- AbilitySticker.abilities sticker
                    pure (heldBy oid (StickerPlacement.timestamp placement, Set.singleton oid, rules))
                )
        _ -> mempty
      -- The fold already took any grant a later removal reaches (CR 613.7).
      pcs = projectAll gs
      recorded oid = PC.grantedRuleAbilities (projectGiven pcs oid gs)
   in if grantsRuleAbilityAnywhere gs then \oid -> stored oid <> stickered oid <> recorded oid else \oid -> stored oid <> stickered oid

-- CR 613.1f: does this modification remove abilities? Total: a new
-- ability-removing Modification must break this build rather than silently answer
-- False.
removesAbilities :: Rewrite.Modification -> Bool
removesAbilities m = case m of
  Modification.LoseAllAbilities _ -> True
  -- CR 613.1f: a removal that names one ability is a removal all the same, so CR
  -- 613.9's first Example, a grant and a removal in timestamp order, sees it too.
  Modification.LoseNamedAbility _ -> True
  -- FALSE, and the one removal arm that answers so. This gate is not CR 613.1f's
  -- classification: it asks whether the affected object's ABILITIES stop
  -- existing, so that gatherStatic can drop what they would have generated. A
  -- keyword removal takes one rule-702 keyword out of the projected map and
  -- leaves every static, activated and triggered ability the object has, so
  -- nothing it generates is gated -- Sky Tether's host keeps talking. The
  -- keyword itself needs no gate here: it lives in the map this fold writes, and
  -- every reader downstream reads the fold's answer.
  Modification.LoseKeyword _ -> False
  -- FALSE for the arm above's reason, widened: a family removal takes rule-702
  -- keywords out of the projected map and leaves every other ability the object
  -- has, so nothing gatherStatic generates is gated.
  Modification.LoseKeywordFamily _ -> False
  Modification.CantHaveKeyword _ -> False
  Modification.GainKeyword _ -> False
  Modification.GainKeywordAtManaCost _ -> False
  -- A grant, the other direction of CR 613.1f, exactly as GainKeyword above and
  -- GainAbility below.
  Modification.GainEnchant _ -> False
  -- FALSE for LoseKeyword's reason: it takes one enchant instance out of the
  -- projected list and leaves every other ability, so nothing is gated.
  Modification.LoseEnchant _ -> False
  Modification.GainCastingPermission _ -> False
  -- The other direction of CR 613.1f: a grant is not a removal, so timestamp
  -- order alone decides whether a granted ability survives Humility. Proven
  -- through the FOLD by Parun.ActivateSpec's "Presence of Gond" pair; this arm's
  -- own answer is a regression fence -- flipping it to True leaves the suite
  -- green.
  Modification.GainAbility _ -> False
  Modification.GainAbilitiesOfSource _ -> False
  Modification.GainKeywordsAmong {} -> False
  Modification.GainCardAbilities _ -> False
  Modification.GainLentKeyword _ -> False
  Modification.GainAbilitiesOfStickers _ -> False
  -- CR 305.7 strips a land's rules text, but as a layer-4 type change performed
  -- by setLandSubtypeTo and the two gates beside it, never a layer-6 removal.
  -- setsLandSubtype is the classification; this one answers CR 613.1f.
  Modification.LandSubtype {} -> False
  Modification.ChosenSubtype {} -> False
  Modification.CreatureSubtype {} -> False
  Modification.AddEverySubtype _ -> False
  Modification.LoseEverySubtype _ -> False
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> False
  Modification.Subtype {} -> False
  Modification.RemoveSubtype _ -> False
  Modification.SetBasePowerToughness {} -> False
  Modification.ModifyPowerToughness {} -> False
  Modification.SwitchPowerToughness -> False
  -- CR 612.5 REPLACES a text box rather than removing abilities, and does it
  -- at layer 3, so CR 613.1f's strip is not what it is.
  Modification.ExchangeTextBoxes -> False
  Modification.AddNamesMatching _ -> False
  Modification.SetName _ -> False
  Modification.InsertNameWords _ -> False
  -- FALSE, ExchangeTextBoxes' posture: the abilities a static ability
  -- generates are gathered off the copiable values, which CR 612.6 leaves
  -- alone, so the full-text ability keeps generating the effect that
  -- replaced its text (CR 613.6).
  Modification.HasFullText _ -> False
  -- CR 613.11 rules-modifying markers rather than layer-6 ability changes.
  Modification.AssignCombatDamage _ -> False
  Modification.AssignCombatDamageAs {} -> False
  -- A grant, GainKeyword's answer above: not a removal.
  Modification.GrantsController _ -> False
  Modification.TapsCounting {} -> False
  Modification.Intensify _ -> False
  Modification.LoyaltyIsToughness -> False
  Modification.NotesExiled -> False
  Modification.LethalDamage _ -> False
  Modification.Goaded _ -> False
  Modification.ChangeWord {} -> False
  Modification.ChosenColorWord -> False
  -- CR 205.1a's card-type set has no ability clause: Song of the Dryads strips
  -- rules text through the LandSubtype Replace it carries beside this.
  Modification.CardType {} -> False
  -- CR 205.1a's removal has no ability clause either.
  Modification.LoseCardType _ -> False
  -- CR 205.4b changes a supertype and says nothing about abilities.
  Modification.AddSupertype _ -> False
  Modification.RemoveSupertype _ -> False
  Modification.Colors {} -> False
  Modification.ChosenColor _ -> False
  Modification.SetController _ -> False
  Modification.SetControllerToSource _ -> False

-- | CR 613.1f / 605.1: does a "loses all abilities" naming `kind` take an
-- ability of kind `k`? Every kind where it names none.
losesKind :: Maybe AbilityKind.AbilityKind -> AbilityKind.AbilityKind -> Bool
losesKind kind k = case kind of
  Nothing -> True
  Just only -> only == k

-- CR 613.1f: does this modification remove EVERY ability the gates below ask
-- about? A named removal does not: it reaches only the ability carrying its
-- name (removesNamed), and a player or rule ability carries none.
wipesAbilities :: Rewrite.Modification -> Bool
wipesAbilities m = case m of
  Modification.LoseNamedAbility _ -> False
  -- None of those abilities is a mana ability (CR 605.1).
  Modification.LoseAllAbilities kind -> losesKind kind AbilityKind.NonManaAbility
  _ -> removesAbilities m

-- CR 613.1f: is this a removal of the ability named `name`?
removesNamed :: Maybe AbilityName.AbilityName -> Rewrite.Modification -> Bool
removesNamed name m = case m of
  Modification.LoseNamedAbility n -> name == Just n
  _ -> False

-- CR 613.1f: were `oid`'s abilities removed by the time layer 6
-- finished, counting only the removers `keep` admits? `keep` narrows the
-- REMOVERS alone, never `cands`: that list is also what the object is projected
-- THROUGH, so filtering it would answer the question against a board the game
-- does not have.
--
-- An ability carrying a removal is never gated by this (removalReaches).
--
-- Each remover's affected set is judged at CR 613.6's decision point (gLowest),
-- not at layer 6. For a static ability's remover it is not re-derived:
-- decisionsUpTo hands back projectWith's own memo, so this gate and the fold
-- cannot drift, CR 613.8's order within the decision layer included. An unkeyed
-- remover is a stored effect, whose set CR 611.2c fixed, so the projectUpTo
-- reading answers it.
-- Parun.ProjectionSpec's "CR 613.8a Silencing Fog strips a creature whose flying
-- a later Aura grants" proves the single-part case.
--
-- Not asked of the remover's own source: order WITHIN layer 6 is CR 613.7
-- timestamp, settled by the fold. CR 305.7's gate asks a related question one
-- level up and settles it by CR 613.8 -- see landTypesSettled.
--
-- `name` is the name of the ability asked about. A WIPE counts for every
-- ability (wipesAbilities); a named removal only for the static ability
-- carrying its name, Nothing for a player or rule ability, which carries none.
-- Parun.ActivateSpec's Synthetic Muted Captain group proves the named removal,
-- and Parun.KeywordTriggerSpec's "CR 613.1f Glittering Lion losing its shield
-- keeps the restriction backup granted it" the rule ability it leaves.
abilitiesRemovedBy :: Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> [Gathered] -> GameState.GameState -> ObjectId.ObjectId -> Bool
abilitiesRemovedBy name keep cands gs oid =
  let counts m = wipesAbilities m || removesNamed name m
      byLowest = Map.fromListWith (<>) (fmap (\c -> (gLowest c, [c])) (filter (\c -> counts (gModification c) && keep c) cands))
      grants = View.controlGrants gs
      removesAt (lyr, cs) =
        let partial = projectUpTo lyr cands oid gs
            decided = decisionsUpTo lyr cands oid gs
            removes c = case gEffect c >>= (\x -> Map.lookup x decided) of
              Just answer -> answer
              Nothing -> affectsWith grants (viewUpToGiven grants lyr cands gs) (gSource c) oid (gAffected c) partial gs
         in Foldable.any removes cs
   in Foldable.any removesAt (Map.toList byLowest)

-- | CR 105.3: the colours an effect gives, replacing an object's colours or
-- joining them under the parenthetical.
withColors :: ChangeMode.ChangeMode -> Set.Set Color.Color -> Set.Set Color.Color -> Set.Set Color.Color
withColors mode new old = case mode of
  ChangeMode.Replace -> new
  ChangeMode.InAddition -> Set.union new old

-- The two keywords rule 702 states as a characteristic-defining ability,
-- expanded for the case where CR 604.3a denies them that status: an instance
-- another object's static ability GRANTS is an ordinary continuous effect,
-- applied in timestamp order rather than at the start of its layer (CR 613.3).
--
--   * CR 702.114a, devoid: Colors Replace with no colours (CR 105.3), layer 5.
--   * CR 702.73a, changeling: AddEverySubtype CreatureType, layer 4.
--
-- Emitted as a second PART of the granting ability rather than an effect of its
-- own, per CR 613.6 and CR 613.7a: one affected set, one timestamp. Neither part
-- is the last word -- a newer colour- or type-changing effect lands on top of it
-- (CR 613.7).
--
-- Both GRANTS run through this: a static ability's by way of staticParts, and a
-- resolution's stored effect by way of gatherGiven's fromStored, where CR 613.7b's
-- creation timestamp replaces CR 613.7a's.
--
-- gatherGiven's other layer-6 producers do not, and none of them can carry either
-- keyword: CR 122.1b's list names neither, so no keyword counter is one, and
-- `designations` and `bestows` emit only menace (CR 701.60c) and rule 702.103b's
-- type line and enchant.
grantedDefiningParts :: Rewrite.Modification -> NonEmpty.NonEmpty Rewrite.Modification
grantedDefiningParts m = case m of
  Modification.GainKeyword Keyword.Type.Devoid -> m :| [Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace Set.empty]
  Modification.GainKeyword Keyword.Type.Changeling -> m :| [Modification.AddEverySubtype SubtypeFamily.CreatureType]
  _ -> m :| []

-- Can a layer-6 removal cost this ability its effect, `lowest` being CR 613.6's
-- decision layer? An ability with a part below layer 6 has started to apply, so
-- CR 613.6 keeps it. One starting IN layer 6 depends on the removal (CR 613.8a's
-- "existence"), so CR 613.8b applies the removal first, in either timestamp
-- order, and it never starts. Parun.ProjectionSpec's "CR 613.8a Humility" group
-- proves it for a printed ability, a full text's and a stored grant's, and
-- data/scenarios/conspicuous-snoop-lends-nothing-under-*-humility.json for one
-- lending abilities.
--
-- An ability that itself removes abilities is answered by removerWaits instead
-- (waitsOnRemoval).
removalReaches :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Layer.Layer -> Bool
removalReaches sa lowest = lowest >= Layer.Ability && not (waitsOnRemoval sa lowest)

-- CR 613.1f: does either layer-6 gate (layerSixGate) take the `n`th static
-- ability of `oid`, `lowest` being its decision layer? permanentParts asks the
-- same of a printed ability, sharing one wipe answer over the permanent's list.
removedFrom :: (Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> ObjectId.ObjectId -> Bool) -> ((ObjectId.ObjectId, Natural.Type.Natural) -> Bool) -> ObjectId.ObjectId -> Natural.Type.Natural -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Layer.Layer -> Bool
removedFrom stripped waited oid n sa lowest =
  (removalReaches sa lowest && stripped (StaticAbility.name sa) (const True) oid)
    || (waitsOnRemoval sa lowest && waited (oid, n))

-- Does this ability start applying in layer 6 carrying a removal of its own?
-- CR 613.8's dependency between such removals is removerWaits'.
waitsOnRemoval :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Layer.Layer -> Bool
waitsOnRemoval sa lowest = lowest == Layer.Ability && Foldable.any removesAbilities (staticParts [] sa)

-- CR 613.8a / 613.8b: the ability-removing static abilities deciding in layer 6
-- that never start, by effect key. One depends on any other removal reaching its
-- source (CR 613.8a's "existence"), so waits for it and finds its ability gone.
-- A stored removal, or one that started below layer 6 (CR 613.6), always
-- applies. Its own removal is no dependency, so Humility under Opalescence still
-- applies; removals reaching each other's sources are a loop and apply in
-- timestamp order (CR 613.8b). A removal that waited reaches nothing, so the
-- rest are re-asked without it (CR 613.8c).
--
-- Judged against `cands`, as abilitiesRemovedBy is. Each is asked as an
-- unnamed ability: no ability-removing static ability in data/cards carries a
-- name. data/scenarios/yixlid-jailer-losing-its-abilities-gives-think-twice-flashback-back.json
-- proves the wait on a stored removal, and Parun.ProjectionSpec's "CR 613.8b a
-- removal losing its own source's abilities" group the wait on another static
-- removal, the loop and the re-ask.
removerWaits :: [Gathered] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, Natural.Type.Natural)
removerWaits cands gs =
  let removers = filter (removesAbilities . gModification) cands
      deciding =
        Set.fromList
          ( do
              c <- removers
              Monad.guard (gLowest c == Layer.Ability)
              Just k <- [gEffect c]
              pure k
          )
      reaches keep (src, _) = abilitiesRemovedBy Nothing keep cands gs src
      started c = maybe True (\x -> Set.notMember x deciding) (gEffect c)
      pending = Set.filter (not . reaches started) deciding
      deps = Map.fromSet (\k -> Set.filter (\k' -> k' /= k && reaches ((== Just k') . gEffect) k) pending) pending
      depsIn alive k = Set.intersection alive (Map.findWithDefault Set.empty k deps)
      settle alive =
        let loops = fmap Graph.flattenSCC (Graph.stronglyConnComp (fmap (\k -> (k, k, Set.toList (depsIn alive k))) (Set.toList alive)))
            loopOf =
              Map.fromList
                ( do
                    l <- loops
                    k <- l
                    pure (k, Set.fromList l)
                )
            outside k = Set.difference (depsIn alive k) (Map.findWithDefault Set.empty k loopOf)
            -- A loop depending on nothing outside it applies.
            applies =
              Set.fromList
                ( do
                    l <- loops
                    Monad.guard (Foldable.all (Set.null . outside) l)
                    l
                )
            waits = Set.filter (not . Set.disjoint applies . outside) alive
         in if Set.null waits then alive else settle (Set.difference alive waits)
   in Set.difference deciding (settle pending)

-- gather's CR 613.1f gates, read against `gated` (gatedFrom, given gather's
-- seed and its "as long as" gate `functioning`): `stripped` for an ability
-- removerWaits does not answer, counting no removal that waited, and `waited`
-- for one it does.
--
-- CR 611.3a: a part whose own clause is false is not in `gated`, so it neither
-- removes nor shapes the board a remover's affected set is decided on (CR
-- 613.6). Heliod at devotion five is a creature to Humility, as
-- heliod-under-an-older-humility-lends-no-vigilance-at-devotion-five proves;
-- a remover whose clause is true strips another object's lending ability, as
-- goblin-king-lends-nothing-under-ray-of-frost-while-it-is-red proves; and a
-- dormant remover is not one another waits for, as
-- yixlid-jailer-under-ray-of-frost-while-it-is-not-red-keeps-think-twice-flashback-away
-- proves.
layerSixGate :: (ObjectId.ObjectId -> Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> [Gathered] -> GameState.GameState -> (Maybe AbilityName.AbilityName -> (Gathered -> Bool) -> ObjectId.ObjectId -> Bool, (ObjectId.ObjectId, Natural.Type.Natural) -> Bool)
layerSixGate functioning ungated gs =
  -- With no remover in the seed there is none in `gated`, which then costs no
  -- second walk.
  if Foldable.any (removesAbilities . gModification) ungated
    then
      let gated = gatedFrom functioning ungated gs
          waits = removerWaits gated gs
       in (\name keep -> abilitiesRemovedBy name (\c -> keep c && notWaited waits c) gated gs, \x -> Set.member x waits)
    else (\_ _ _ -> False, const False)

-- Is this part not one of a removal that waited (removerWaits)?
notWaited :: Set.Set (ObjectId.ObjectId, Natural.Type.Natural) -> Gathered -> Bool
notWaited waits = maybe True (\x -> Set.notMember x waits) . gEffect

-- One static ability's parts, ready to fold: CR 613.6's unit. (src, n) is the
-- key every part carries, so projectWith can tell that a layer-4 part and a
-- layer-7b part are one effect sharing one affected set, and so the fold's
-- decision for a one-part ability reaches abilitiesRemovedBy too.
--
-- CR 612: text changes affecting the SOURCE rewrite each part's subtype words
-- first.
--
-- `removed` is CR 613.1f's answer for the source (removalReaches). It costs an
-- ability all of its parts.
--
-- `functioning` is the "as long as" gate (CR 611.3a), answered by
-- conditionHolds at the ability's lowest layer, and costs the ability all its
-- parts unconditionally: a clause that is false never let the effect start to
-- apply. `rulesText` is gRulesText.
gatherStatic :: (Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> ObjectId.ObjectId -> Timestamp.Timestamp -> [(TextWord.TextWord, TextWord.TextWord)] -> (Layer.Layer -> Bool) -> Bool -> Natural.Type.Natural -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> [Gathered]
gatherStatic functioning src ts changes removed rulesText n sa =
  let ms = staticParts changes sa
      key = Just (src, n)
      -- CR 613.6's decision point, computed once for the whole ability and
      -- copied onto each of its parts.
      lowest = Foldable.minimum (fmap layer ms)
      -- CR 612.1: rewritten because the affected clause is rules text too.
      -- Short-circuited, since WordSwap.rewrite walks the whole tree even for an
      -- empty pair list and the SBA sweep reruns gather at every priority.
      affected =
        if Foldable.null changes
          then StaticAbility.affected sa
          else Rewrite.rewriteAffected changes (StaticAbility.affected sa)
      one m2 =
        MkGathered
          { gEffect = key,
            gSource = src,
            gAffected = affected,
            gLayer = layer m2,
            gLowest = lowest,
            gTimestamp = ts,
            gDefining = StaticAbility.characteristicDefining sa,
            gCounter = False,
            gRulesText = rulesText,
            gOrder = Nothing,
            gModification = m2,
            gClause = clauseOf changes sa
          }
      parts = fmap one (NonEmpty.toList ms)
      lives = staticLives functioning changes lowest sa
   in -- Cheap test first: `removed`'s projection is forced only if it matters.
      if not lives || removed lowest then [] else parts

-- CR 604.3a(2): a static ability an effect GRANTS is no characteristic-defining
-- one, whatever its text, so its effect takes CR 613.7's timestamp order.
asGranted :: StaticAbility.StaticAbility ability -> StaticAbility.StaticAbility ability
asGranted sa = sa {StaticAbility.characteristicDefining = False}

-- The parts one printed static ability contributes. CR 612 rewrites each printed
-- modification first, since grantedDefiningParts then emits engine-minted parts
-- that are not card text for CR 612 to reach.
staticParts :: [(TextWord.TextWord, TextWord.TextWord)] -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> NonEmpty.NonEmpty Rewrite.Modification
staticParts changes sa = StaticAbility.modifications sa >>= grantedDefiningParts . Rewrite.rewriteModification changes

-- The "as long as" gate (CR 611.3a) for ONE printed static ability, asked at CR
-- 613.6's decision point -- the minimum layer over its parts. Shared so
-- gatherStatic and textChangeStaticsGiven agree. CR 612.1: the clause is printed
-- text like the affected clause beside it, so the same word swap reaches it.
staticLives :: (Layer.Layer -> NonEmpty.NonEmpty Rewrite.Modification -> Condition.Type.Condition -> Bool) -> [(TextWord.TextWord, TextWord.TextWord)] -> Layer.Layer -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
staticLives functioning changes lowest sa =
  maybe True (functioning lowest (staticParts changes sa)) (clauseOf changes sa)

-- CR 612.1: the ability's "as long as" clause with the source's text changes
-- applied, since the clause is printed text too.
clauseOf :: [(TextWord.TextWord, TextWord.TextWord)] -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe Condition.Type.Condition
clauseOf changes sa = fmap (\c -> if Foldable.null changes then c else Rewrite.rewriteCondition changes c) (StaticAbility.condition sa)

-- CR 122.1j's affected set: the creature the counter's bearer, an Equipment, is
-- attached to. Named here rather than written inline so counterGathered's `at`
-- stays one line.
--
-- The HasCardType conjunct is UNPROVEN by any board, and structurally so: the
-- only state it changes is CR 704.5n's window, an Equipment still attached to
-- something that stopped being a creature, and CR 208.3 clears that permanent's
-- power there (noncreaturePT) -- so a +1/+0 landing on it reads the same as
-- none. CR 208.3a says as much of the rules themselves: such an effect "is
-- created even though it doesn't do anything unless that permanent becomes a
-- creature". Stated because rule 122.1j states it, and because the same
-- conjunct on a modification CR 208.3 does not mask is observable, which
-- Parun.ProjectionSpec's Basilisk Collar case proves. Its "CR 208.3 leaves a hone
-- counter's host nothing to read the bonus off" is the board that shows the
-- masking; both stay in Haskell, since a scenario cannot attach an Equipment to a
-- non-creature to reach CR 704.5n's window.
honeAffected :: Affected.Affected
honeAffected =
  Affected.Matching
    ( Filter.Type.And
        [ Filter.Type.HasCardType CardType.Creature,
          Filter.Type.HasAttached (Filter.Type.And [Filter.Type.IsSource, Filter.Type.HasSubtype Subtype.Type.Equipment])
        ]
    )

-- CR 123.6 / 123.7 / 123.8 / 613.7k: each sticker on an object is a
-- continuous effect at the sticker's own timestamp -- a name sticker's word in
-- layer 3 (CR 612.9), an ability sticker's abilities in layer 6 (CR 613.1f)
-- and a P/T sticker's numbers in layer 7b (CR 613.4b). Every object: the name
-- and ability stickers reach a card in any zone, the P/T sticker a creature or
-- a creature or Vehicle card (setsPT), and a hidden-zone move has already
-- taken the sticker off (CR 123.5). What the sticker says (CR 123.6-123.9,
-- Game.stickerContent) decides the layer; what an ability sticker grants is
-- handed over unread (stickerGrants).
--
-- A static ability's grant is gathered from the stickered object, as a stored
-- grant's is (View.grantedStaticAbilitiesOf), and a rule ability's is read
-- off it by grantedRuleAbilities.
--
-- Unprinted: a player or self-cost ability on an ability sticker, or a keyword
-- rule 702 states as a static ability, would need a read beside those; no
-- sheet prints one, and Parun.StickerSpec's "no committed ability sticker
-- carries an ability stickerGathered cannot grant" keeps one out of
-- data/sticker-sheets/.
stickerGathered :: GameState.GameState -> [Gathered]
stickerGathered gs =
  let at oid placement lyr affected m =
        MkGathered
          { gEffect = Nothing,
            gSource = oid,
            gAffected = affected,
            gLayer = lyr,
            gLowest = lyr,
            gTimestamp = StickerPlacement.timestamp placement,
            gDefining = False,
            gCounter = False,
            gRulesText = False,
            gOrder = Nothing,
            gModification = m,
            gClause = Nothing
          }
      itself oid = Affected.TheseObjects (Set.singleton oid)
      -- CR 123.8 / 208.3a: a creature, or a creature or Vehicle card off the
      -- battlefield. On the battlefield CR 208.3 (noncreaturePT) masks a
      -- Vehicle until it becomes a creature.
      setsPT =
        Affected.MatchingAnywhere
          ( Filter.Type.And
              [ Filter.Type.IsSource,
                Filter.Type.Or [Filter.Type.HasCardType CardType.Creature, Filter.Type.HasSubtype Subtype.Type.Vehicle]
              ]
          )
      parts oid placement = case Game.stickerContent (StickerPlacement.sticker placement) gs of
        Just (StickerContent.Name ws) ->
          do
            Just k <- [StickerPlacement.position placement]
            pure (at oid placement Layer.Text (itself oid) (Modification.InsertNameWords NameInsertion.MkNameInsertion {NameInsertion.word = ws, NameInsertion.after = k}))
        Just (StickerContent.Ability sticker) -> fmap (at oid placement Layer.Ability (itself oid)) (stickerGrants sticker)
        Just (StickerContent.PowerToughness pt) ->
          [at oid placement Layer.SetPT setsPT (Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Type.Literal (PowerToughnessSticker.power pt))) (Just (Quantity.Type.Literal (PowerToughnessSticker.toughness pt)))))]
        -- CR 123.9.
        Just StickerContent.Art -> []
        Nothing -> []
      -- A fold rather than Map.toList, so an object with no sticker -- nearly
      -- every one, walked on every projection -- allocates nothing (#4698).
      stickered oid obj rest =
        if Seq.null (Object.stickers obj)
          then rest
          else
            ( do
                placement <- Foldable.toList (Object.stickers obj)
                parts oid placement
            )
              <> rest
   in Map.foldrWithKey stickered [] (GameState.objects gs)

-- CR 123.7 / 613.1f: an ability sticker's abilities as layer-6 grants, one per
-- keyword instance and one per other ability, none of them read.
stickerGrants :: AbilitySticker.AbilitySticker -> [Rewrite.Modification]
stickerGrants sticker =
  Foldable.concatMap (\(k, n) -> List.genericReplicate n (Modification.GainKeyword k)) (Map.toList (AbilitySticker.keywords sticker))
    <> fmap Modification.GainAbility (AbilitySticker.abilities sticker)
    <> fmap Modification.GainCastingPermission (AbilitySticker.castingPermissions sticker)

-- Does a sticker write a modification satisfying `p`? The fifth road onto an
-- object, beside a battlefield permanent's static ability, storedWrites,
-- elsewhereGrants and the counters, asked by the minting gates. A regression fence: no committed sheet's keyword mints a
-- replacement or combat restriction.
stickerWrites :: (Rewrite.Modification -> Bool) -> GameState.GameState -> Bool
stickerWrites p gs = Foldable.any (p . gModification) (stickerGathered gs)

-- CR 122.1a / 613.4c: +1/+1 and -1/-1 counters modify P/T in layer 7c, as one
-- synthetic ModifyPowerToughness per KIND. CR 122.1b / 613.1f: a keyword counter
-- grants its keyword in layer 6, one grant per counter, since that layer counts
-- instances. CR 122.1j: a hone counter is layer 7c too (CR 613.1g's header), and
-- is the one kind whose part names an object other than the one carrying it.
--
-- CR 613.7c: each is stamped from Object.counterTimestamps, the moment its kind
-- was put on, which is also why the two P\/T kinds emit separately rather than
-- as one net delta.
counterGathered :: GameState.GameState -> [Gathered]
counterGathered gs =
  let fromObject oid = case Game.lookupObject oid gs of
        Nothing -> []
        Just obj ->
          let cs = Object.counters obj
              at kind lyr m =
                MkGathered
                  { gEffect = Nothing,
                    gSource = oid,
                    gAffected = Affected.TheseObjects (Set.singleton oid),
                    gLayer = lyr,
                    gLowest = lyr,
                    gTimestamp = Map.findWithDefault (Object.timestamp obj) kind (Object.counterTimestamps obj),
                    gDefining = False,
                    gCounter = True,
                    gRulesText = False,
                    gOrder = Nothing,
                    gModification = m,
                    gClause = Nothing
                  }
              deltaOf kind sign =
                let d = sign * toInteger (Map.findWithDefault 0 kind cs)
                 in if d /= 0
                      then [at kind Layer.ModifyPT (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal d) (Quantity.Type.Literal d)))]
                      else []
              pt = deltaOf CounterKind.PlusOnePlusOne 1 <> deltaOf CounterKind.MinusOneMinusOne (-1) <> Foldable.concatMap otherPT (Map.toList cs)
              -- CR 122.1a's other +X/+Y counters, one part per kind for the same
              -- reason the two above are.
              otherPT (kind, n) = case kind of
                CounterKind.UnsafePowerToughness power toughness
                  | n > 0 -> [at kind Layer.ModifyPT (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal (power * toInteger n)) (Quantity.Type.Literal (toughness * toInteger n))))]
                _ -> []
              -- CR 122.1j / 613.4c: a hone counter sits on the EQUIPMENT and gives
              -- +1/+0 to the creature that Equipment is attached to, so this is
              -- the one kind whose recipient is not its bearer. Not the bearer's
              -- own id but CR 301.5a's equipped creature, read live: the bonus
              -- follows the Equipment when it moves and is gone the moment it
              -- comes off, and unattached the set is empty.
              --
              -- Both of the rule's restrictions are the filter's. HasAttached's
              -- nest is the BEARER, IsSource naming it, so "on an Equipment" is a
              -- subtype read of this counter's own object; HasCardType is the
              -- HOST, so "any creature that Equipment is attached to" excludes one
              -- that has stopped being a creature and the CR 704.5n sweep has not
              -- yet unattached. The same affected set an Equipment's printed
              -- "equipped creature gets +N/+0" names (Bonesplitter), CR 301.5f
              -- restricting that phrase to a creature the same way.
              --
              -- Both reads are CR 613.1d's layer 4, asked from a layer 7c part:
              -- viewOfCharacteristics reaches the bearer through `peers` at the
              -- fold's own depth, so the question is answered by the layers
              -- already applied rather than by re-entering gather.
              honed =
                let n = toInteger (Map.findWithDefault 0 CounterKind.Hone cs)
                 in if n /= 0
                      then [(at CounterKind.Hone Layer.ModifyPT (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Type.Literal n) (Quantity.Type.Literal 0)))) {gAffected = honeAffected}]
                      else []
              grantOf (kind, n) = case kind of
                CounterKind.Keyword kw -> List.genericReplicate n (at kind Layer.Ability (Modification.GainKeyword kw))
                CounterKind.PlusOnePlusOne -> []
                CounterKind.MinusOneMinusOne -> []
                -- CR 122.1e: a loyalty counter grants nothing, and no CR 613 layer
                -- reads loyalty.
                CounterKind.Loyalty -> []
                -- CR 715.3: nor a lore counter.
                CounterKind.Lore -> []
                -- Nor a defense counter: no CR 613 layer reads defense either.
                CounterKind.Defense -> []
                -- Nor a time counter (CR 702.63a).
                CounterKind.Time -> []
                CounterKind.Age -> []
                -- Nor a fade counter (CR 702.32a).
                CounterKind.Fade -> []
                -- CR 122.1j: emitted by `honed` above rather than here, because
                -- what it modifies is another object's power.
                CounterKind.Hone -> []
                -- CR 122.1a: emitted by `pt` above.
                CounterKind.UnsafePowerToughness _ _ -> []
                -- CR 122.1c: a shield counter is not a keyword counter, so it must
                -- make no grant here. shieldOf mints its effects instead.
                CounterKind.Shield -> []
                -- CR 122.1h: nor a finality counter, for the shield counter's
                -- reason -- it is not CR 122.1b's keyword counter and grants
                -- nothing. finalityOf mints its replacement effect instead.
                CounterKind.Finality -> []
                -- CR 122.1d: nor a stun counter, for the same reason. stunOf
                -- mints its replacement effect instead.
                CounterKind.Stun -> []
                -- Nor a level counter: CR 711.2a states a leveler's grants as
                -- static abilities of the card, which gatherStatic applies.
                CounterKind.Level -> []
                -- Nor a card-named counter: CR 122.1 letters no such kind, so no
                -- CR 613 layer reads one, and what reads the count is always the
                -- card's own condition (Quantity.ObjectCounters) rather than this
                -- fold. UNPROVEN by any board -- a grant that names nothing and no
                -- grant at all are indistinguishable, so there is no assertion to
                -- write here rather than one nobody wrote.
                CounterKind.Named _ -> []
           in pt <> honed <> Foldable.concatMap grantOf (Map.toList cs)
   in -- CR 122.1a / 122.1b: on a card in any zone a counter can stay in (CR 122.2).
      Foldable.concatMap fromObject (Set.toList (GameState.battlefield gs) <> Game.allStacks gs <> Set.toList (GameState.exile gs) <> Set.toList (GameState.command gs))
        <> foldZoneCards GameState.graveyard fromObject gs

-- CR 702.103b: a BESTOWED object -- a spell cast bestowed, or the permanent it
-- became -- "becomes an Aura enchantment and gains enchant creature". The three
-- modifications are Parun.Engine.Keyword.bestowModifications, stated beside the
-- keyword they come from; this walk only decides WHICH objects carry them, at
-- what timestamp, and in which layers.
--
-- Read off Object.bestowed on every projection rather than stored as a
-- ContinuousEffect when the cast completes, and that is what makes the rule's
-- own duration fall out: the effects last "until the spell or the permanent it
-- becomes ceases to be bestowed", CR 400.7 would have left a stored effect
-- naming the SPELL's id behind at CR 608.3c's move, and Parun.Types.Expiry can
-- say no such thing. designationGathered below is the same posture toward CR
-- 701.60c's "for as long as it's suspected".
--
-- The STACK as well as the battlefield, unlike the two walks below it: rule
-- 702.103b starts the effect "as a spell cast bestowed is put onto the stack",
-- and a spell whose type line the effect has not reached is one CR 601.2c would
-- have judged as a creature spell.
--
-- AND THE ZONES A CAST IS PROPOSED FROM (Parun.Engine.Cast.castZones), which is CR
-- 702.103d: "when casting a spell bestowed, only its characteristics as modified
-- by the bestow ability are evaluated to determine if it can be cast". That gate
-- runs one step ahead of rule 601.2a's move, on the card where it lies, so
-- Parun.Engine.Cast.proposedFor stamps a candidate-local copy of the board there
-- and this walk is what makes the stamp visible. The LIBRARY is one of them,
-- for a CR 601.3 permission to cast while searching
-- (Parun.Engine.Cast.castableWhileSearching): Parun.CastSpec's "CR 702.103d a
-- bestow card cast while searching is judged as an Aura" proves it.
--
-- A card in one of those zones takes its OWN timestamp here, where the stack
-- incarnation takes the new and later one CR 613.7d gives it at the move. The two
-- orders differ only against another layer-4 card-type effect reaching a card
-- outside the battlefield, which no gate in the engine and no assertion in the
-- suite distinguishes.
--
-- CR 613.7a: rule 702.103a makes bestow a STATIC ability, so the effect it
-- generates takes the timestamp of the object that ability is on -- and takes a
-- new one when that object does, which is what CR 608.3c's move gives the
-- permanent. So Object.timestamp is the reading the rule asks for rather than a
-- convenience, and designationGathered below reads it for the same reason.
bestowGathered :: GameState.GameState -> [Gathered]
bestowGathered gs =
  let fromObject oid = case Game.lookupObject oid gs of
        Just obj
          | Object.bestowed obj ->
              fmap
                ( \m ->
                    MkGathered
                      { gEffect = Nothing,
                        gSource = oid,
                        gAffected = Affected.TheseObjects (Set.singleton oid),
                        gLayer = layer m,
                        gLowest = layer m,
                        gTimestamp = Object.timestamp obj,
                        gDefining = False,
                        gCounter = False,
                        gRulesText = False,
                        gOrder = Nothing,
                        gModification = m,
                        gClause = Nothing
                      }
                )
                Keyword.bestowModifications
        _ -> []
   in -- Asked of the object map first: almost no board has one, and every
      -- card in every zone is a lookup of its own.
      if Foldable.any Object.bestowed (GameState.objects gs)
        then
          Foldable.concatMap fromObject (Set.toList (GameState.battlefield gs) <> Game.allStacks gs <> Set.toList (GameState.exile gs) <> Set.toList (GameState.command gs))
            <> foldZoneCards GameState.hand fromObject gs
            <> foldZoneCards GameState.graveyard fromObject gs
            <> foldZoneCards GameState.library fromObject gs
        else []

-- CR 701.60c / 613.1f: a SUSPECTED permanent has menace, emitted as a layer-6
-- grant on the permanent itself. Read off Object.designations on every
-- projection rather than stamped when the designation is set, which IS "for as
-- long as it's suspected". The rule's other half, "can't block", is a combat
-- restriction and lives in Parun.Engine.CombatRestriction, reading the SAME
-- timestamp through abilityRemovalAfter so one sentence gets one order.
-- docs/decisions/which-timestamp-the-suspected-designations-abilities-have.md.
designationGathered :: GameState.GameState -> [Gathered]
designationGathered gs =
  let fromObject oid = case Game.lookupObject oid gs of
        Nothing -> []
        Just obj
          | Set.member Designation.Suspected (Object.designations obj) ->
              [ MkGathered
                  { gEffect = Nothing,
                    gSource = oid,
                    gAffected = Affected.TheseObjects (Set.singleton oid),
                    gLayer = Layer.Ability,
                    gLowest = Layer.Ability,
                    gTimestamp = Object.timestamp obj,
                    gDefining = False,
                    gCounter = False,
                    gRulesText = False,
                    gOrder = Nothing,
                    gModification = Modification.GainKeyword Keyword.Type.Menace,
                    gClause = Nothing
                  }
              ]
          | otherwise -> []
   in Foldable.concatMap fromObject (Set.toList (GameState.battlefield gs))

-- CR 400.7g / 613.1f: the ability an effect granted a card that ALLOWED it to be
-- cast "continues to apply to the new object that card became after it moved to
-- the stack", emitted as a layer-6 grant on the spell itself; and CR 611.2f's
-- keywords a player effect gives a spell as it is cast, one grant each, so two give two instances (CR
-- 702.85c, Dark Apostle's ruling).
--
-- Read off Object.castGrants on every projection, designationGathered above's
-- posture: the grant that wrote it is anchored to the GRAVEYARD object's id and
-- CR 400.7 mints a fresh one on the stack, so there is no stored effect left to
-- reach the spell -- the stamp Parun.Engine.Cast.stampCastGrant makes at CR
-- 601.2b is the only thing that crossed. Only a GRANTED keyword is stamped
-- (Cast.grantedCastKeyword), so a printed flashback is not counted twice.
--
-- THE STACK only, which is rule 400.7g's own scope -- "the new object that card
-- became after it MOVED TO THE STACK" -- and Object.newIncarnation clears the
-- field at the next move either way. The board Parun.Engine.Game.asSpell prices
-- a proposed cast on sees CR 611.2f's convoke too: data/scenarios' "Wand of the
-- Worldsoul's convoke is spent by the next spell" proves the castability gate
-- reads it.
--
-- CR 613.7b/613.7d: the timestamp here is the SPELL's, where rule 613.7 would
-- order by the granting effect's. They differ only against a removal reaching
-- spells alone and created between the grant and the cast; no printed card does
-- that (Scryfall, 2026-11-04).
castGrantGathered :: GameState.GameState -> [Gathered]
castGrantGathered gs =
  let fromObject oid obj =
        fmap (\keyword -> (MkGathered {gEffect = Nothing, gSource = oid, gAffected = Affected.TheseObjects (Set.singleton oid), gLayer = Layer.Ability, gLowest = Layer.Ability, gTimestamp = Object.timestamp obj, gDefining = False, gCounter = False, gRulesText = False, gOrder = Nothing, gModification = Modification.GainKeyword keyword, gClause = Nothing})) (Object.castGrants obj)
      onStack oid obj rest = if Object.zone obj == Zone.Stack then fromObject oid obj <> rest else rest
   in Map.foldrWithKey onStack [] (GameState.objects gs)

-- CR 702.99a's static ability: "for as long as this card is encoded on that
-- creature, that creature has" the trigger Keyword.cipherTrigger builds, emitted
-- as a layer-6 grant from the card in exile with the card's timestamp (CR
-- 613.7a). Read off GameState.encoded on every projection, which IS "for as long
-- as": CR 702.99c's two conditions are the card still in exile under the id the
-- encode filed, and the creature still on the battlefield. Both reads are a
-- REGRESSION FENCE: CR 400.7 gives a card or creature that comes back a new id
-- the row never named, so no test can tell either read from its absence.
--
-- The keyword is read off the card's ability face (abilityFaceOf), not its
-- projection, which this gather is part of. The two differ only under an effect
-- that changes the abilities of a card in exile.
encodedGathered :: GameState.GameState -> [Gathered]
encodedGathered gs =
  let fromRow (card, creature) = case Game.lookupObject card gs of
        Just cardObj
          | Set.member card (GameState.exile gs),
            Set.member creature (GameState.battlefield gs),
            not (Object.exiledFaceDown cardObj),
            maybe False (Map.member Keyword.Type.Cipher . Face.keywords) (View.abilityFaceOf card cardObj gs) ->
              [ MkGathered
                  { gEffect = Nothing,
                    gSource = card,
                    gAffected = Affected.TheseObjects (Set.singleton creature),
                    gLayer = Layer.Ability,
                    gLowest = Layer.Ability,
                    gTimestamp = Object.timestamp cardObj,
                    gDefining = False,
                    gCounter = False,
                    gRulesText = False,
                    gOrder = Nothing,
                    gModification = Modification.GainAbility (GrantedAbility.Triggered (Keyword.cipherTrigger card)),
                    gClause = Nothing
                  }
              ]
        _ -> []
   in Foldable.concatMap fromRow (Map.toList (GameState.encoded gs))

-- A characteristic a projection holds, at the coarseness CR 613.8a's dependency
-- question needs: applying one effect can only change what another applies to if
-- it WRITES something that one READS.
--
-- NECESSARY and not sufficient, deliberately. `movesSet` screens on an aspect
-- overlap and then CONFIRMS by applying the other effect and re-asking the
-- affected set (`changesAt`), so an over-declared read costs that confirmation
-- and never a different order; `movableLayers` and `countingLayers` over-admit
-- for the same reason. Under-declaring is the defect this type can carry, which
-- is why `filterReads` and `modificationWrites` are exhaustive.
--
-- Names an aspect of ONE object's projection, with no way to say WHOSE, and that
-- is not a shortfall: `unitWrites` names no object either, and the per-object
-- question is `changesAt`'s. So a cross-object atom declares the aspects it reads
-- off ANOTHER object as if they were the candidate's, and an aspect qualified by
-- WHOSE would still have to match a plain write of the same aspect -- an identical
-- order for a larger type; see #357.
--
-- That confirmation goes board-wide once filterReadsPeers says the filter can
-- read a second projection, which is what makes a cross-object row load-bearing
-- rather than a fence: `changesAt` applies the other effect everywhere it applies
-- and re-asks the set through the resulting board. Parun.ProjectionSpec's "CR
-- 613.8a an Aura's host is animated under it" proves it.
data Aspect
  = Types
  | Subtypes
  | -- CR 205.4 / 613.1d: layer 4 writes supertypes too, and CR 205.4b keeps them
    -- independent of card types.
    Supertypes
  | Colors
  | -- CR 109.3 / 613.1f: abilities are characteristics, so a keyword is an
    -- aspect exactly as a subtype is.
    Keywords
  | PowerA
  | Controller
  deriving (Bounded, Enum, Eq, Ord)

-- Every Aspect -- what a filter reads when its answer can turn on an arbitrary
-- Condition, whose Compares sides are full Quantities and so range over all of
-- filterReads through Quantity.Count.
everyAspect :: Set.Set Aspect
everyAspect = Set.fromList [minBound .. maxBound]

-- The candidate's controller, or nothing for its owner: only CR 407.3's ante
-- cards change an owner, by a one-shot write, so no Modification writes
-- Object.owner. Nothing for its caster either, a CR 400.7d stamp, nor whose
-- pile it was cast from, a CR 601.2a one, nor who
-- played it, a CR 305.1 one, nor its
-- protector, a CR 310.9a designation no Modification writes.
holderReads :: Holder.Holder -> Set.Set Aspect
holderReads holder = case holder of
  Holder.Controller -> Set.singleton Controller
  Holder.Owner -> Set.empty
  Holder.Caster -> Set.empty
  Holder.CastFromPile -> Set.empty
  Holder.PlayedBy -> Set.empty
  Holder.Protector -> Set.empty
  Holder.Exiler -> Set.empty
  Holder.Putter -> Set.empty

-- What a comparison's operand reads off a projection: the source's or the
-- candidate's own other measure. A bound object's number arrives on the Context
-- already projected, and a slot's amount is a binding.
operandReads :: Operand.Operand -> Set.Set Aspect
operandReads operand = case operand of
  Operand.OfSource measure -> measureReads measure
  -- Counters, which no layer writes (CR 122.1).
  Operand.OfSourceCounters _ -> Set.empty
  Operand.Own measure -> measureReads measure
  Operand.OfBound _ -> Set.empty
  Operand.Literal _ -> Set.empty
  Operand.AmountInSlot _ -> Set.empty
  Operand.EnclosingAmount -> Set.empty
  -- A player's counters or life total, no object's projection.
  Operand.Yours _ -> Set.empty
  -- The source's choice, a field of the object no layer writes.
  Operand.ChosenNumber -> Set.empty
  -- Another object's projection, declared as the candidate's (Aspect's note).
  Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates measure scope) ->
    measureReads measure <> case scope of
      CandidateScope.EveryCandidate -> Set.empty
      CandidateScope.SameController -> holderReads Holder.Controller

-- Does an anchor read a peer projection? A group's pool and Host's object, for
-- filterReadsPeers' Shares and HasChosenColor alike.
anchorReadsPeers :: Anchor.Anchor nested -> Bool
anchorReadsPeers anchor = case anchor of
  Anchor.AnyObject {} -> True
  Anchor.Host -> True
  Anchor.Bound _ _ -> False
  Anchor.Spliced _ -> False
  Anchor.Evaluated -> False
  Anchor.Source -> False
  Anchor.YourCommander -> False
  Anchor.SpentMana -> False

-- Does a comparison's operand read another object's projection? Only
-- OfEachOtherCandidate's, the other candidates'.
operandReadsOthers :: Operand.Operand -> Bool
operandReadsOthers operand = case operand of
  Operand.OfEachOtherCandidate _ -> True
  Operand.Literal _ -> False
  Operand.OfSource _ -> False
  Operand.OfSourceCounters _ -> False
  Operand.Own _ -> False
  Operand.OfBound _ -> False
  Operand.AmountInSlot _ -> False
  Operand.EnclosingAmount -> False
  Operand.Yours _ -> False
  Operand.ChosenNumber -> False

-- CR 208.1 / 613.4: power and toughness are layer 7's, and CR 105.2's colours
-- layer 5's (CR 613.1e); CR 202.3 reads the mana cost, which layer 1 alone sets
-- (CR 707.2) and no Modification writes.
measureReads :: Measure.Measure -> Set.Set Aspect
measureReads measure = case measure of
  Measure.Power -> Set.singleton PowerA
  Measure.Toughness -> Set.singleton PowerA
  Measure.TotalPowerAndToughness -> Set.singleton PowerA
  -- Layers 7a and 7b write it, and PowerA is all of layer 7: over-declared,
  -- which costs CR 613.8's general path and never an answer.
  Measure.BasePower -> Set.singleton PowerA
  Measure.BaseToughness -> Set.singleton PowerA
  Measure.ManaValue -> Set.empty
  Measure.ColorCount -> Set.singleton Colors
  -- CR 205.3m's creature types are layer 4's (CR 613.1d). A regression fence
  -- rather than a proved behaviour: Diligent Zookeeper reads the count in
  -- layer 7c, where nothing writes a subtype, so answering Set.empty leaves
  -- its scenarios green (mutated 2026-11-13).
  Measure.CreatureTypeCount -> Set.singleton Subtypes
  -- CR 205.2a's card types are layer 4's (CR 613.1d). A fence: Rendmaw,
  -- Creaking Nest counts them in a trigger, which no layer reads.
  Measure.CardTypeCount -> Set.singleton Types
  -- CR 306.5c's counters are no layer's; being a planeswalker is layer 4's.
  Measure.Loyalty -> Set.singleton Types
  -- CR 709.5c's designations are no layer's, and the halves they sit on are
  -- copiable values (CR 709.5), layer 1's -- ManaValue's reason.
  Measure.UnlockedDoors -> Set.empty
  Measure.LockedDoors -> Set.empty
  -- CR 601.2b: a choice made as the spell was cast, no layer's.
  Measure.ModesChosen -> Set.empty
  -- CR 601.2c: likewise.
  Measure.TargetCount -> Set.empty
  -- Filter.HasActivatedAbility's reads, whose field it counts.
  Measure.ActivatedAbilityCount -> everyAspect
  Measure.TotalKeywordValue _ -> Set.singleton Keywords
  -- CR 601.2i: a position in the turn's casts, no layer's.
  Measure.CastOrdinal -> Set.empty

-- Which aspects a Trait's values read, for Filter.Shares and
-- Aggregation.MostSharing alike.
traitReads :: Trait.Trait -> Set.Set Aspect
traitReads trait = case trait of
  Trait.Color -> Set.singleton Colors
  -- NAMES, which have no Aspect, HasName's reason.
  Trait.Name -> Set.empty
  -- An OWNER, which CR 108.3 fixes when the game starts and no Modification
  -- writes.
  Trait.Owner -> Set.empty
  Trait.Controller -> Set.singleton Controller
  Trait.Sector -> Set.empty
  Trait.CreatureType -> Set.singleton Subtypes
  Trait.LandType -> Set.singleton Subtypes
  Trait.CardType _ -> Set.singleton Types
  Trait.CardTypeSet -> Set.singleton Types
  -- Measure.ManaValue's reading, and for its reason.
  Trait.ManaValue -> Set.empty
  -- IsAttackingPlaneswalker's, and a regression fence for its reason.
  Trait.Attacked -> Set.fromList [Controller, Types]

-- Which aspects a Filter reads. Exhaustive on purpose: a new Filter arm reading
-- a projected characteristic must be classified here, or CR 613.8a would
-- silently stop seeing dependencies through it.
--
-- IsAttacking reads nothing, which CR 506.4 makes look otherwise: parun stores
-- attacking as a combat record (CR 109.3), and every writer of that record runs
-- BETWEEN projections, so it is a fixed input to any single projection. What
-- that costs is timing, not dependency.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
filterReads :: Filter.Type.Filter Keyword.Type.Keyword -> Set.Set Aspect
filterReads f = case f of
  Filter.Type.HasCardType _ -> Set.singleton Types
  Filter.Type.HasSupertype _ -> Set.singleton Supertypes
  Filter.Type.HasColor _ -> Set.singleton Colors
  -- Reads the CANDIDATE's trait; the anchored object's arrive on the Context.
  Filter.Type.Shares trait anchor -> traitReads trait <> foldMap filterReads (Filter.anchorFilter anchor)
  Filter.Type.HasSubtype _ -> Set.singleton Subtypes
  -- CR 305.6's land types; the slot's colours arrive on the Context.
  Filter.Type.ProducesColorOf _ -> Set.fromList [Types, Subtypes]
  -- CR 106.7 reads every ability of both objects, which no one Aspect names.
  Filter.Type.CouldProduceTypeOf _ -> everyAspect
  -- Reads no aspect: CR 201.1's names have no Aspect, so CR 613.8a's dependency
  -- cannot turn on the layer-3 writes of them (AddNamesMatching, SetName,
  -- InsertNameWords).
  Filter.Type.HasName _ -> Set.empty
  Filter.Type.NameWordsAtLeast _ -> Set.empty
  -- HasName's answer, for HasName's reason: the rule's side of CR 206.3 is a
  -- constant, and the candidate's side is a name.
  Filter.Type.HasNameOriginallyPrintedIn _ -> Set.empty
  -- CR 613.1f: layer 6 adds and removes abilities.
  Filter.Type.HasKeyword _ -> Set.singleton Keywords
  -- The same aspect, read one step coarser.
  Filter.Type.HasKeywordFamily _ -> Set.singleton Keywords
  Filter.Type.HasEnchant _ -> Set.singleton Keywords
  Filter.Type.HasProtectionFrom _ -> Set.singleton Keywords
  -- The candidate's measure, and the source's or its own other one where the
  -- operand reads a projection: Aspect names an aspect of one object's
  -- projection, with no way to say "the source's". A bound object's number
  -- arrives on the Context already projected, and a slot's amount is a binding.
  Filter.Type.Measures m -> measureReads (Measures.measure m) <> operandReads (Measures.operand m)
  Filter.Type.ControllerIs holder -> holderReads Holder.Controller <> holderReads holder
  Filter.Type.HeldBy holder _ -> holderReads holder
  -- The candidate's controller; who holds the role is a fact about the game.
  Filter.Type.ControlledByRole _ -> Set.singleton Controller
  Filter.Type.HeldByBound holder _ -> holderReads holder
  Filter.Type.HeldByPlayer holder _ -> holderReads holder
  Filter.Type.HeldByRecipient holder -> holderReads holder
  -- The holder, and whatever the nest's board atoms (Controls) read of each
  -- permanent: Count.playerMatches bakes them at match time.
  Filter.Type.HeldByMatching holder g -> holderReads holder <> filterReads g
  Filter.Type.IsSource -> Set.empty
  Filter.Type.BecameSource -> Set.empty
  Filter.Type.PaidWithManaFromSource -> Set.empty
  -- Reads an IDENTITY, IsBound's answer below.
  Filter.Type.IsObject _ -> Set.empty
  -- CR 115.1 / 109.3: a target is a property of a stack object and no
  -- characteristic, so no Modification writes one.
  Filter.Type.TargetsSource -> Set.empty
  -- DESCENT where its siblings above read nothing: the nest is matched against
  -- the TARGET's view, so whatever aspect it asks of that object is an aspect a
  -- Modification can move.
  Filter.Type.TargetsOnlyOne g -> filterReads g
  Filter.Type.TargetsMatching g -> filterReads g
  Filter.Type.TargetedBy g -> filterReads g
  Filter.Type.WouldDestroy g -> filterReads g
  Filter.Type.TargetsPlayer _ -> Set.empty
  -- Reads an IDENTITY, which CR 109.3 does not count as a characteristic.
  Filter.Type.IsBound _ -> Set.empty
  Filter.Type.IsTarget -> Set.empty
  -- Never in a layer effect's filter (CR 603.4's lint), so it reads no aspect.
  Filter.Type.CouldBeTargetedBy _ -> Set.empty
  -- Reads the CANDIDATE's controller: the bound object's controller, or its
  -- HOST's under Hop.Host, arrives on the Context, already projected.
  Filter.Type.ControllerRelatesToBound {} -> Set.singleton Controller
  -- Reads NAMES at both ends too, HasName's answer one indirection along: the
  -- chosen half is not a projection at all, and the other has no Aspect.
  Filter.Type.HasChosenName {} -> Set.empty
  -- Reads the candidate's COLOURS, HasColor's answer above: the chosen half is no
  -- projection at all, and CR 613.1e's layer writes the other, so an effect that
  -- recolours a creature (Painter's Servant) moves an affected set written with
  -- this atom.
  Filter.Type.HasChosenColor anchor -> Set.singleton Colors <> foldMap filterReads (Filter.anchorFilter =<< anchor)
  -- Reads the candidate's COLOURS and SUBTYPES, HasColor's and HasSubtype's
  -- answers (and HasName's, which has no Aspect); the notes are no projection.
  Filter.Type.Noted _ -> Set.fromList [Colors, Subtypes]
  -- Reads the candidate's SUBTYPES, HasSubtype's answer: the chosen half arrives
  -- on the Context baked at production, and CR 613.1d's layer writes the other.
  Filter.Type.HasChosenSubtype _ -> Set.singleton Subtypes
  -- HasCardType's answer, the chosen half arriving on the Context.
  Filter.Type.HasChosenCardType _ -> Set.singleton Types
  Filter.Type.IsExiledWithSource _ -> Set.empty
  Filter.Type.IsLastExiledWithSource -> Set.empty
  Filter.Type.IsChosenObject -> Set.empty
  -- Reads the candidate's CONTROLLER, ControllerRelatesToBound's answer above: rule
  -- 702.16k's other half is an owner, which CR 108.3 never projects.
  Filter.Type.OfChosenPlayer -> Set.singleton Controller
  Filter.Type.NameStartsLikeCarrierSticker -> Set.empty
  Filter.Type.OfRelatedPlayer _ -> Set.singleton Controller
  Filter.Type.OfSpecificPlayer _ -> Set.singleton Controller
  Filter.Type.OfBoundPlayer _ -> Set.singleton Controller
  Filter.Type.IsPlayer _ -> Set.empty
  Filter.Type.IsPlayerInRole _ -> Set.empty
  -- Reads a CONTROLLER rather than a characteristic (CR 109.3 lists none).
  Filter.Type.IsControllerOfBound _ -> Set.empty
  -- Over-declared deliberately, as CanHostSubject is: the atom reads every
  -- permanent's controller plus whatever its nest reads of each.
  Filter.Type.Controls _ g -> Set.insert Controller (filterReads g)
  -- Reads a ZONE's size, which is no object's characteristic (CR 109.3) and no
  -- Modification writes; every zone change happens between projections. Plus
  -- whatever the nest reads of each card, over-declared for Controls' reason.
  Filter.Type.CardsInZone _ _ g -> filterReads g
  -- A life total, which no Modification writes (CR 119.1).
  Filter.Type.HasLife _ -> Set.empty
  -- Whatever the reframed filter reads of the same candidate.
  Filter.Type.FromPerspective (FilterPerspective.OfBound _) g -> filterReads g
  -- And the seat it is reframed to.
  Filter.Type.FromPerspective (FilterPerspective.OfHolder holder) g -> holderReads holder <> filterReads g
  -- Over-declared for Controls' reason: each bound object's holder plus whatever
  -- the nest reads of it.
  Filter.Type.HoldsBoundAtLeast held -> holderReads (HoldsBound.holder held) <> filterReads (HoldsBound.filter held)
  Filter.Type.IsAttacking _ -> Set.empty
  -- Reads nothing, for IsAttacking's reason and off the same map: what a creature
  -- is attacking is no characteristic of it (CR 109.3).
  Filter.Type.IsAttackingPlayer _ -> Set.empty
  -- Reads TWO aspects of the ATTACKED permanent, unlike every other combat atom
  -- here, and declares both as the candidate's own for the reason the note on
  -- Aspect gives. What is attacked is still no characteristic (CR 109.3); the
  -- planeswalker the entry is followed to has characteristics like any other.
  --
  -- CONTROLLER, because CR 508.1b names the attacked planeswalker's controller
  -- and CR 613.1b's layer 2 writes that. TYPES, because CR 506.4 stops a
  -- planeswalker being attacked when it stops being a planeswalker and CR 613.1d's
  -- layer 4 writes card types -- the conjunct viewOfCharacteristics forces through
  -- `peers`.
  --
  -- Both halves are a REGRESSION FENCE rather than a proven line, and no longer for
  -- a structural reason: `changesAt` now sees a cross-object edge, and the pair
  -- that proves it is Parun.ProjectionSpec's "CR 613.8a an Aura's host is animated
  -- under it". What blocks a board HERE is CR 506.4's own record --
  -- Combat.attackingNothing is sampled between projections and answers Nothing
  -- ahead of either conjunct -- so mutating either half away leaves the suite
  -- green. Kept because under-declaring is the defect this function can carry.
  Filter.Type.IsAttackingPlaneswalker _ -> Set.fromList [Controller, Types]
  -- Reads TYPES and the battle's holder, over-declared as the candidate's own
  -- for the atom above's reason: CR 506.4 stops a battle being attacked when it
  -- stops being a battle, and CR 613.1d's layer 4 writes card types, the
  -- conjunct viewOfCharacteristics forces through `peers`. A REGRESSION FENCE for
  -- the atom above's reason.
  --
  -- A PROTECTOR holder declares nothing, for IsAttacking's reason: CR 310.9's protector is a designation stored on the battle
  -- (Object.protector), chosen as it enters (CR 310.9a) and moved only by CR
  -- 310.9f -- no layer writes it, and this type has no aspect naming it.
  Filter.Type.IsAttackingBattle holder _ -> Set.insert Types (holderReads holder)
  -- Reads nothing, for IsAttacking's reason and off the same record -- who was
  -- declared attacked is no characteristic of anything.
  Filter.Type.DeclaredAttackedThisCombat _ -> Set.empty
  -- Reads nothing, for IsAttacking's reason and off the same record.
  Filter.Type.IsBlocking g -> foldMap filterReads g
  Filter.Type.HasBlockStatus _ -> Set.empty
  -- Reads nothing: no Modification writes TurnRegisters.events, and a block
  -- partner is a snapshot filed with it, TappedForManaThisTurn's reason.
  Filter.Type.DeclaredThisTurn _ _ -> Set.empty
  -- Reads nothing: no Modification writes TurnRegisters.couldAttackThisTurn.
  Filter.Type.CouldAttackThisTurn -> Set.empty
  -- Reads nothing, for IsAttacking's reason and off the same record: no
  -- Modification writes TurnRegisters.combat.
  Filter.Type.DeclaredAttackerThisCombat -> Set.empty
  Filter.Type.DeclaredBlockerThisCombat -> Set.empty
  Filter.Type.HadToAttackThisCombat -> Set.empty
  -- Reads PC.goadedBy, which Modification.Goaded writes under Keywords.
  Filter.Type.IsGoaded -> Set.singleton Keywords
  Filter.Type.LeftLibraryThisTurn _ -> Set.empty
  -- CR 702.122d reads nothing a layer writes, IsAttacking's reason one rule
  -- over: the prohibition is gathered outside the layer system (CR 613.11) and
  -- handed in on the context, so it is a fixed input to any single projection.
  Filter.Type.CantPayKeywordCost _ -> Set.empty
  -- A source filter reads the event's riders, filed with the log.
  Filter.Type.DealtDamageThisTurn {} -> Set.empty
  -- Reads nothing a layer writes: a player's life is no characteristic.
  Filter.Type.LostLifeThisTurn -> Set.empty
  -- Reads nothing: no Modification writes TurnRegisters.activationsThisTurn.
  Filter.Type.ActivatedThisTurn -> Set.empty
  -- Reads nothing: no Modification writes the turn's log.
  Filter.Type.ActedThisTurn _ -> Set.empty
  Filter.Type.DealtDamageTo asked -> case DealtDamageTo.party asked of
    DamagedParty.HolderOfCandidate holder -> holderReads holder
    _ -> Set.empty
  -- CR 110.2: the player it entered under falls back to its controller now.
  Filter.Type.EnteredThisTurn entered
    | Maybe.isJust (EnteredZone.under entered) -> Set.singleton Controller
    | otherwise -> Set.empty
  Filter.Type.CountersMovedThisTurn _ _ -> Set.empty
  Filter.Type.ActedOnThisTurn _ -> Set.empty
  Filter.Type.ConvokedSourceThisTurn -> Set.empty
  Filter.Type.TappedToPaySourceThisTurn _ -> Set.empty
  -- Reads the CONTROLLER, which layer 2 moves: CR 302.6's continuity claim is
  -- about a player, and Parun.Engine.Summoning.checkControlContinuity drops the settle when
  -- that player stops controlling the object.
  Filter.Type.ControlledSinceTurnBegan -> Set.singleton Controller
  -- The window is the CONTROLLER's.
  Filter.Type.AttackedInControllersLastTurn -> Set.singleton Controller
  -- The nest's own reads, declared as if they were the CANDIDATE's even though
  -- they are the HOST's -- exactly right rather than merely safe, for the reason
  -- the note on Aspect above gives. The attachment itself reads nothing, for
  -- IsAttacking's reason: CR 109.3 keeps what an Aura enchants off the
  -- characteristics, so no Modification writes Object.attachedTo, and CR 303.4's
  -- attaching runs between projections as CR 110.1's zone change does.
  Filter.Type.AttachedTo g -> filterReads g
  -- A record filed when the object left, which no Modification writes.
  Filter.Type.BeforeMove _ -> Set.empty
  -- A snapshot filed with the turn's log, BeforeMove's reason.
  Filter.Type.TappedForManaThisTurn _ -> Set.empty
  -- Over-declared for Controls' reason: whatever the nest reads of each
  -- attacker. The combat record itself is no characteristic.
  Filter.Type.IsAttackedBy g -> filterReads g
  -- The nest's own reads again, declared as if they were the CANDIDATE's even
  -- though they are an ATTACHER's -- exactly right rather than merely safe, for
  -- the atom above's reason. The attachment itself reads nothing, for that atom's
  -- reason too: no Modification writes Object.attachedTo.
  Filter.Type.HasAttached g -> filterReads g
  Filter.Type.IsAttachedTo anchor -> foldMap filterReads (Filter.anchorFilter anchor)
  Filter.Type.IsEvaluated -> Set.empty
  Filter.Type.IsHostOfSource -> Set.empty
  Filter.Type.EnteredWithSource -> Set.empty
  Filter.Type.CounterLinkedToSource _ -> Set.empty
  Filter.Type.AttachedNoLaterThanSource -> Set.empty
  -- Over-declared deliberately, per the note on Aspect above: the characteristics
  -- behind this atom are the candidate's (CR 301.5) and the subject's (CR
  -- 702.5a), and nothing distinguishes the two here.
  Filter.Type.CanHostSubject -> Set.fromList [Types, Subtypes, Colors, Keywords, PowerA, Controller]
  -- Over-declared for CanHostSubject's reason, one direction over: the
  -- characteristics behind this atom are the CANDIDATE's -- its subtypes (CR
  -- 303.4, CR 301.5) and its enchant ability (CR 702.5a) -- and the fixed host's,
  -- which that ability is read against, and nothing here distinguishes the two
  -- either.
  Filter.Type.CanAttachToSubject -> Set.fromList [Types, Subtypes, Colors, Keywords, PowerA, Controller]
  -- Over-declared for CanHostSubject's reason: an entry prohibition's class (CR
  -- 614.17d) and, for an Aura, its enchant ability, read against every possible
  -- host.
  Filter.Type.CanEnterBattlefield -> Set.fromList [Types, Subtypes, Colors, Keywords, PowerA, Controller]
  -- CR 205.2a: the card types of the SUBJECT's host, and nothing of the
  -- candidate at all. Narrower than the two atoms above because the read is
  -- exact -- one characteristic of one other object -- and declared even so,
  -- since a layer-4 write (Song of the Dryads' CardType Replace) moves this answer.
  Filter.Type.HostOfSubjectHasCardType _ -> Set.singleton Types
  -- Reads nothing: no Modification writes Object.source.
  Filter.Type.IsToken -> Set.empty
  Filter.Type.IsCard -> Set.empty
  -- Reads nothing either: no Modification writes CR 903.3's designation.
  Filter.Type.IsCommander -> Set.empty
  -- Reads nothing, for the atom above's reason and off the same record: CR
  -- 113.3's two kinds are told apart by Parun.Types.Source, which no Modification
  -- writes.
  Filter.Type.IsActivatedAbility _ -> Set.empty
  -- Reads nothing, for the atom above's reason: CR 113.1c's question is answered
  -- off Parun.Types.Source too.
  Filter.Type.IsAbility -> Set.empty
  -- Reads nothing, for the atom above's reason: CR 114.5's question is answered
  -- off Parun.Types.Source, and being an emblem is none of CR 109.3's
  -- characteristics, so no Modification can write it.
  Filter.Type.IsEmblem -> Set.empty
  -- Reads nothing of the CANDIDATE: CR 113.7's nest is about its source, whose
  -- characteristics come through `peers` -- filterReadsPeers descends.
  Filter.Type.FromSource _ -> Set.empty
  -- CR 110.5: tap status is not a characteristic, so no layer writes it.
  Filter.Type.IsTapped -> Set.empty
  -- CR 110.5a again, one status category over: face-up/face-down is not a
  -- characteristic either, so no layer writes it.
  Filter.Type.IsFaceDown -> Set.empty
  -- Reads NOTHING even though the nest names characteristics, and this is the
  -- one atom carrying a Filter that does not descend into it: CR 708.12 reads
  -- the PRINTED card, which is Parun.Engine.Game.faceUpFaceOf and which no layer
  -- can reach, so no Modification can make the nest flip.
  Filter.Type.RepresentedByCard _ -> Set.empty
  -- CR 406.3a leaves a face-down exiled card no characteristics at all, so
  -- being one is not a characteristic either and no layer writes it.
  Filter.Type.IsExiledFaceDown -> Set.empty
  Filter.Type.HasExileMark _ -> Set.empty
  -- Reads nothing: CR 712.6c/e make which face is up the thing characteristics
  -- are read OFF rather than one of them, so no Modification writes Object.face.
  Filter.Type.Transformed -> Set.empty
  -- Reads nothing, IsToken's reason: what represents an object is no
  -- characteristic (CR 109.3).
  Filter.Type.IsDoubleFaced -> Set.empty
  -- CR 109.3 / 613.1f: the aspect GainAbility, LoseNamedAbility and
  -- LoseAllAbilities write, Aspect having no finer grain than "the abilities".
  -- Parun.ProjectionSpec's "CR 613.8a a granted activated ability puts the
  -- creature into the Ascent's set" proves the Keywords half load-bearing.
  --
  -- Every OTHER aspect for the "as long as" gate (CR 611.3a):
  -- viewOfCharacteristics fills this field through
  -- abilitiesFromCharacteristics, which keeps an ability only while
  -- Condition.holds answers True, and a Condition's Compares sides are full
  -- Quantities -- so the gate's reads are the range of quantityReads, which
  -- through Quantity.Count's own filterReads is every constructor of Aspect.
  -- EXACT rather than a shortcut: filterReads is syntactic in the Filter, and
  -- this atom's syntax carries no gate to narrow by. Over-declared only as
  -- CanHostSubject is -- an extra read costs changesAt a confirmation, never a
  -- different order. Parun.ProjectionSpec's "CR 613.8a the Nexus satisfies the
  -- Ogre's gate, so the Ogre joins the Conversion's set" proves the Subtypes
  -- half.
  --
  -- The kinds also hold CR 305.6's intrinsic "{T}: Add [mana symbol]", which
  -- Projection.View.viewOfCharacteristics adds off the projected card types and
  -- subtypes. Those are layer 4 (CR 613.1d), so a subtype write moves the
  -- answer of every kind but NonManaAbility: Blood Moon's LandSubtype gives a
  -- nonbasic the Mountain ability it did not have. CR 613.1f's layer-6 wipe
  -- reaches the intrinsic ability too (ProjectedCharacteristics.lostAbilities)
  -- through Keywords, which this row already declares. The Subtypes read for
  -- that intrinsic ability is a REGRESSION FENCE rather than a proved
  -- behaviour: no card in data/cards/ writes a mana-ability kind of this atom
  -- into an Affected or a Count position.
  Filter.Type.HasActivatedAbility _ _ -> everyAspect
  -- CR 113.1a: the atom above's reads, of which its field is a disjunct
  -- (Count.characteristicsHaveAbility).
  Filter.Type.HasAbility _ -> everyAspect
  -- CR 400.1 / 109.3: a zone is not a characteristic, so no Modification writes
  -- one and no layer's ordering turns on this atom.
  Filter.Type.IsInZone _ -> Set.empty
  -- CR 601.2a / 109.3: the zone a spell was cast from is no more a characteristic
  -- than the zone it is in, so no Modification writes one.
  Filter.Type.WasCastFrom _ -> Set.empty
  -- CR 601.2h / 109.3: the mana that paid for an object is no characteristic of
  -- it, so no Modification writes Object.manaSpent and no layer's ordering turns
  -- on this atom.
  Filter.Type.TagWasSpent _ -> Set.empty
  Filter.Type.Paid _ -> Set.empty
  Filter.Type.EnteredUsing _ -> Set.empty
  -- CR 719.2a: a copiable value, which only layer 1 writes and no Aspect names,
  -- HasName's reason.
  Filter.Type.IsPrototyped -> Set.empty
  -- CR 723.3c / 109.3: how a spell was cast is no characteristic, WasCastFrom's
  -- reason.
  Filter.Type.IsPreparedSpell -> Set.empty
  -- CR 700.2: the modes a spell prints and was cast with, no layer's Aspect.
  Filter.Type.IsModal -> Set.empty
  -- CR 716.2b / 721.2b / 723.2b: a copiable value, IsPrototyped's reason.
  Filter.Type.HasInsetFrame _ -> Set.empty
  -- Reads nothing: CR 701.54b keeps the ring-bearer designation off the copiable
  -- values, so no Modification writes Object.ringBearerFor.
  Filter.Type.IsRingBearer -> Set.empty
  Filter.Type.IsPaired -> Set.empty
  Filter.Type.IsPairedWith anchor -> foldMap filterReads (Filter.anchorFilter anchor)
  Filter.Type.IsBlockPartnerOf anchor _ -> foldMap filterReads (Filter.anchorFilter anchor)
  Filter.Type.BandmateOfSource -> Set.empty
  -- Reads nothing, for that atom's reason. What CR 701.60c hangs off `Suspected`
  -- IS in layer 6, but that is what the designation WRITES, not what this reads.
  Filter.Type.HasDesignation _ -> Set.empty
  -- The count reads nothing: CR 109.3's characteristics do not include
  -- counters. The P/T a +1/+1 counter grants is CR 613.4c's, applied over the
  -- top of the set. The operand reads what a Measures atom's does.
  Filter.Type.HasCounters _ operand _ -> operandReads operand
  -- CR 122.1 again, and reading nothing for the atom above's reason: CR 109.3's
  -- list of characteristics has no counters in it, whichever kind is asked about.
  Filter.Type.HasCountersOfAnyKind -> Set.empty
  -- CR 109.3's characteristics hold no stickers.
  Filter.Type.HasSticker _ -> Set.empty
  Filter.Type.Stickered -> Set.empty
  -- The measure read, as the Measures atom's.
  Filter.Type.MeasureParity measure _ -> measureReads measure
  Filter.Type.ManaCostRepeatsSymbol -> Set.empty
  Filter.Type.ManaCostHasSymbol _ -> Set.empty
  Filter.Type.HasManaCost _ -> Set.empty
  Filter.Type.And fs -> foldMap filterReads fs
  Filter.Type.Or fs -> foldMap filterReads fs
  Filter.Type.Not g -> filterReads g
  Filter.Type.Unwritten g -> filterReads g

-- Whether a Filter's answer can turn on ANOTHER object's projection: the seven
-- Filter.View fields viewOfCharacteristics fills through `peers` --
-- attachedToView, attachedViews, blockedViews, blocksThisTurn,
-- attackingPlaneswalker, attackingBattle and
-- activatedAbilityCosts -- and the
-- OfEachOtherCandidate operand's Filter.Context.candidateMeasures, since
-- Filter.matches reads no other channel into a second object and every other
-- field of that view comes from the candidate's own partial or from the
-- GameState, which no layer writes.
--
-- What it buys is which arm of `movesSet` runs: a filter answering False here
-- reads exactly what it read before the other effect was applied, at every object
-- that effect did not land on, so `changesHere` asks only where it did land.
-- Exhaustive, and over-approximating is the safe direction -- a True costs the
-- board-wide re-ask, a wrong False loses a dependency.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
filterReadsPeers :: Filter.Type.Filter Keyword.Type.Keyword -> Bool
filterReadsPeers f = case f of
  -- The atoms that read a peer view directly, off a field of the candidate's
  -- own view.
  Filter.Type.AttachedTo _ -> True
  -- A record filed when the object left, not a projection of a second object.
  Filter.Type.BeforeMove _ -> False
  Filter.Type.TappedForManaThisTurn _ -> False
  Filter.Type.HasAttached _ -> True
  Filter.Type.IsAttackingPlaneswalker _ -> True
  Filter.Type.IsAttackingBattle _ _ -> True
  -- CR 115.1's target view comes through `peers` too, whatever the nest asks of
  -- it -- so True outright rather than by descent.
  Filter.Type.TargetsOnlyOne _ -> True
  Filter.Type.TargetsMatching _ -> True
  -- The stack objects' views come through the Context, WouldDestroy's reason.
  Filter.Type.TargetedBy _ -> True
  -- The destroyed permanents' views come through the resolution's Context, a
  -- second object's projection all the same; True, the safe direction.
  Filter.Type.WouldDestroy _ -> True
  -- And the two that reach one through a GATE rather than a field:
  -- abilitiesFromCharacteristics runs the "as long as" condition (CR 611.3a)
  -- through Condition.holds, which takes `peers` to any object at all.
  -- Parun.ProjectionSpec's "CR 613.8a the Nexus satisfies the Ogre's gate, so the
  -- Ogre joins the Conversion's set" proves it.
  Filter.Type.HasActivatedAbility _ _ -> True
  -- The atom above's gate, its field being a disjunct of this one's.
  Filter.Type.HasAbility _ -> True
  -- Over-declared, as filterReads over-declares the same two: viewOfCharacteristics
  -- answers both False outright, so no board can move them, but the subject whose
  -- characteristics CR 301.5 and CR 702.5a compare against is another object.
  Filter.Type.CanHostSubject -> True
  Filter.Type.CanAttachToSubject -> True
  Filter.Type.CanEnterBattlefield -> True
  -- True for the two atoms above's reason: CR 205.2a's read is of the subject's
  -- HOST, which is another object's projection.
  Filter.Type.HostOfSubjectHasCardType _ -> True
  -- DESCENT where a flat False would be right: Filter.matches answers this atom
  -- False outright, Parun.Engine.Count.bakePerspective having settled it between
  -- projections, so the nest is not read here at all. Descending only costs the
  -- re-ask.
  Filter.Type.Controls _ g -> filterReadsPeers g
  -- DESCENT for Controls' reason.
  Filter.Type.IsAttackedBy g -> filterReadsPeers g
  -- DESCENT for the atom above's reason, and where filterReads deliberately does
  -- not descend: CR 708.12's nest is matched against viewOfCard, which takes no
  -- `peers` and no board at all.
  Filter.Type.RepresentedByCard g -> filterReadsPeers g
  -- DESCENT: CR 113.7's nest is matched against the source's view, which comes
  -- through `peers`.
  Filter.Type.FromSource g -> filterReadsPeers g
  Filter.Type.And fs -> Foldable.any filterReadsPeers fs
  Filter.Type.Or fs -> Foldable.any filterReadsPeers fs
  Filter.Type.Not g -> filterReadsPeers g
  Filter.Type.Unwritten g -> filterReadsPeers g
  -- Everything below reads the candidate's own view field, or the Context, or the
  -- GameState -- never a second projection.
  Filter.Type.HasCardType _ -> False
  Filter.Type.HasSupertype _ -> False
  Filter.Type.HasColor _ -> False
  -- The anchored object's traits arrive on the Context -- the source's owner
  -- read off Object.owner rather than off a projection -- and the candidate's
  -- own come from its partial, so no PEER is projected.
  -- A group anchor reads every view of its pool (Filter.Context.battlefieldViews,
  -- graveyardViews, exiledViews, castViews), and Host the candidate's attachedToView.
  -- The attacked planeswalker is a peer, as IsAttackingPlaneswalker's is.
  Filter.Type.Shares trait anchor -> trait == Trait.Attacked || anchorReadsPeers anchor
  Filter.Type.HasSubtype _ -> False
  Filter.Type.ProducesColorOf _ -> False
  Filter.Type.CouldProduceTypeOf _ -> True
  Filter.Type.HasName _ -> False
  Filter.Type.NameWordsAtLeast _ -> False
  Filter.Type.HasNameOriginallyPrintedIn _ -> False
  Filter.Type.HasKeyword _ -> False
  Filter.Type.HasKeywordFamily _ -> False
  Filter.Type.HasEnchant _ -> False
  Filter.Type.HasProtectionFrom _ -> False
  -- The SOURCE's and a bound object's numbers arrive on the Context, which
  -- affectsGiven builds with Filter.contextFor -- no projection of a second
  -- object is read -- except OfEachOtherCandidate's, which are the other
  -- candidates' projections.
  Filter.Type.Measures m -> operandReadsOthers (Measures.operand m)
  Filter.Type.ControllerIs _ -> False
  Filter.Type.HeldBy _ _ -> False
  Filter.Type.ControlledByRole _ -> False
  Filter.Type.HeldByBound _ _ -> False
  Filter.Type.HeldByPlayer _ _ -> False
  Filter.Type.HeldByRecipient _ -> False
  -- Over-declared: the nest is baked per holder AT MATCH TIME
  -- (Count.playerMatches), so a Controls in it counts other permanents'
  -- projections (Sheltering Prayers' lands).
  Filter.Type.HeldByMatching _ _ -> True
  Filter.Type.IsSource -> False
  Filter.Type.BecameSource -> False
  Filter.Type.PaidWithManaFromSource -> False
  Filter.Type.IsObject _ -> False
  Filter.Type.TargetsSource -> False
  Filter.Type.TargetsPlayer _ -> False
  Filter.Type.IsBound _ -> False
  Filter.Type.IsTarget -> False
  Filter.Type.CouldBeTargetedBy _ -> False
  -- The bound object's controller arrives on the Context, filled by
  -- Parun.Engine.Target.slotContext, and under Hop.Host its HOST's, filled by
  -- Parun.Engine.Resolve.Slots.effectContext -- no peer projection is read here.
  Filter.Type.ControllerRelatesToBound {} -> False
  Filter.Type.HasChosenName {} -> False
  -- The source's chosen colour arrives on the Context, read off ObjectChoices.colors
  -- rather than off a projection; the candidate's own colours come from its
  -- partial, so no PEER is projected, but for an anchor's, as Shares reads it.
  Filter.Type.HasChosenColor anchor -> Foldable.any anchorReadsPeers anchor
  Filter.Type.Noted _ -> False
  -- The source's chosen subtype arrives on the Context, baked onto the mana unit
  -- at production; the candidate's own subtypes come from its partial, so no PEER
  -- is projected.
  Filter.Type.HasChosenSubtype _ -> False
  Filter.Type.HasChosenCardType _ -> False
  Filter.Type.IsExiledWithSource _ -> False
  Filter.Type.IsLastExiledWithSource -> False
  Filter.Type.IsChosenObject -> False
  -- The player is named outright or by the Context; the candidate's own
  -- controller and owner are read off its view, so no PEER is projected.
  Filter.Type.OfChosenPlayer -> False
  Filter.Type.NameStartsLikeCarrierSticker -> False
  Filter.Type.OfRelatedPlayer _ -> False
  Filter.Type.OfSpecificPlayer _ -> False
  Filter.Type.OfBoundPlayer _ -> False
  Filter.Type.IsPlayer _ -> False
  Filter.Type.IsPlayerInRole _ -> False
  Filter.Type.IsControllerOfBound _ -> False
  -- DESCENT for Controls' reason.
  Filter.Type.CardsInZone _ _ g -> filterReadsPeers g
  Filter.Type.HasLife _ -> False
  -- DESCENT for Controls' reason.
  Filter.Type.FromPerspective _ g -> filterReadsPeers g
  -- DESCENT for Controls' reason.
  Filter.Type.HoldsBoundAtLeast held -> filterReadsPeers (HoldsBound.filter held)
  Filter.Type.IsAttacking _ -> False
  Filter.Type.IsAttackingPlayer _ -> False
  Filter.Type.DeclaredAttackedThisCombat _ -> False
  -- CR 509.1g: the attackers a blocker blocks come through `peers`.
  Filter.Type.IsBlocking g -> Maybe.isJust g
  Filter.Type.HasBlockStatus _ -> False
  -- CR 509.3f: a block partner's view rests on its view through `peers`
  -- (Count.blocksThisTurn), under its snapshot.
  Filter.Type.DeclaredThisTurn _ role -> Maybe.isJust (Filter.blockPartner role)
  Filter.Type.CouldAttackThisTurn -> False
  Filter.Type.DeclaredAttackerThisCombat -> False
  Filter.Type.DeclaredBlockerThisCombat -> False
  Filter.Type.HadToAttackThisCombat -> False
  Filter.Type.IsGoaded -> False
  Filter.Type.LeftLibraryThisTurn _ -> False
  -- CR 702.122d reads the CONTEXT's gathered set rather than any field of a
  -- peer's view, so no second projection can change its answer.
  Filter.Type.CantPayKeywordCost _ -> False
  Filter.Type.DealtDamageThisTurn {} -> False
  Filter.Type.LostLifeThisTurn -> False
  Filter.Type.ActivatedThisTurn -> False
  Filter.Type.ActedThisTurn _ -> False
  Filter.Type.DealtDamageTo _ -> False
  Filter.Type.EnteredThisTurn _ -> False
  Filter.Type.CountersMovedThisTurn _ _ -> False
  Filter.Type.ActedOnThisTurn _ -> False
  Filter.Type.ConvokedSourceThisTurn -> False
  Filter.Type.TappedToPaySourceThisTurn _ -> False
  Filter.Type.ControlledSinceTurnBegan -> False
  Filter.Type.AttackedInControllersLastTurn -> False
  Filter.Type.IsAttachedTo anchor -> Maybe.isJust (Filter.anchorFilter anchor)
  Filter.Type.IsEvaluated -> False
  Filter.Type.IsHostOfSource -> False
  Filter.Type.EnteredWithSource -> False
  Filter.Type.CounterLinkedToSource _ -> False
  Filter.Type.AttachedNoLaterThanSource -> False
  Filter.Type.IsToken -> False
  Filter.Type.IsCard -> False
  Filter.Type.IsCommander -> False
  Filter.Type.IsActivatedAbility _ -> False
  Filter.Type.IsAbility -> False
  Filter.Type.IsEmblem -> False
  Filter.Type.IsTapped -> False
  Filter.Type.IsFaceDown -> False
  Filter.Type.IsExiledFaceDown -> False
  Filter.Type.HasExileMark _ -> False
  Filter.Type.Transformed -> False
  Filter.Type.IsDoubleFaced -> False
  Filter.Type.IsInZone _ -> False
  Filter.Type.WasCastFrom _ -> False
  Filter.Type.TagWasSpent _ -> False
  Filter.Type.Paid _ -> False
  Filter.Type.EnteredUsing _ -> False
  Filter.Type.IsPrototyped -> False
  Filter.Type.IsPreparedSpell -> False
  Filter.Type.IsModal -> False
  Filter.Type.HasInsetFrame _ -> False
  Filter.Type.IsRingBearer -> False
  Filter.Type.IsPaired -> False
  Filter.Type.IsPairedWith anchor -> Maybe.isJust (Filter.anchorFilter anchor)
  Filter.Type.IsBlockPartnerOf anchor _ -> Maybe.isJust (Filter.anchorFilter anchor)
  Filter.Type.BandmateOfSource -> False
  Filter.Type.HasDesignation _ -> False
  Filter.Type.HasCounters _ operand _ -> operandReadsOthers operand
  Filter.Type.HasCountersOfAnyKind -> False
  Filter.Type.HasSticker _ -> False
  Filter.Type.Stickered -> False
  Filter.Type.MeasureParity {} -> False
  Filter.Type.ManaCostRepeatsSymbol -> False
  Filter.Type.ManaCostHasSymbol _ -> False
  Filter.Type.HasManaCost _ -> False

-- filterReadsPeers through an affected set. TheseObjects names ids (CR 611.2c)
-- and Attached reads its source's attachment (CR 303.4m); neither builds a view.
affectedReadsPeers :: Affected.Affected -> Bool
affectedReadsPeers a = case a of
  Affected.TheseObjects _ -> False
  Affected.Attached -> False
  Affected.Matching f -> filterReadsPeers f
  Affected.MatchingAnywhere f -> filterReadsPeers f
  -- An amount counts across the board, so any one is taken to read a peer:
  -- over-declaring costs changesAt and never an order (Aspect's note).
  Affected.MatchingOffBattlefield f _ amount -> filterReadsPeers f || Maybe.isJust amount
  Affected.AttachedPlayerControls f -> filterReadsPeers f
  Affected.PlayedThisWay _ -> False

-- Which aspects a Modification writes -- the other half of the pair above.
--
-- The arms that write Keywords: GainKeyword, LoseKeyword, LoseKeywordFamily,
-- CantHaveKeyword, GainEnchant and LoseAllAbilities per CR 613.1f, both subtype-setting arms per
-- CR 305.7, and ChangeWord per CR 612.1, a text change reaching the land
-- type inside a landwalk keyword.
--
-- ChangeWord also rewrites PC.characteristicPT, deliberately not PowerA:
-- this asks what a modification writes IN ITS OWN LAYER, and the rewritten CDA
-- is still unevaluated there (CR 613.8a clause (c)).
modificationWrites :: Rewrite.Modification -> Set.Set Aspect
modificationWrites m = case m of
  Modification.GainKeyword _ -> Set.singleton Keywords
  -- Writes PC.keywords exactly as the arm above does; that the cost comes from
  -- the receiver changes what is written, not where.
  Modification.GainKeywordAtManaCost _ -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.enchant, which Aspect has no finer grain for
  -- than Keywords -- CR 702.5a's enchant is an ability, and
  -- Filter.CanHostSubject, the atom that reads it, declares Keywords. A
  -- REGRESSION FENCE rather than a proved behaviour: no board in the pool makes
  -- another effect's affected set depend on a granted enchant, so Set.empty here
  -- leaves the suite green.
  Modification.GainEnchant _ -> Set.singleton Keywords
  Modification.LoseEnchant _ -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.castingPermissions, a CR 601.3 ability
  -- Filter.HasAbility reads, which declares Keywords. A REGRESSION FENCE: no
  -- board in the pool grants a permission to a creature an affected set asks
  -- this of.
  Modification.GainCastingPermission _ -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.activatedAbilities or .triggeredAbilities,
  -- which Aspect has no finer grain for than Keywords -- the same answer
  -- LoseNamedAbility gives below, this being the same write in the other
  -- direction. Filter.HasActivatedAbility reads the first list, through
  -- abilitiesFromCharacteristics, and Filter.HasAbility both.
  --
  -- Parun.ProjectionSpec's "CR 613.8a a granted activated ability puts the
  -- creature into the Ascent's set" proves it.
  Modification.GainAbility _ -> Set.singleton Keywords
  Modification.GainAbilitiesOfSource _ -> Set.singleton Keywords
  Modification.GainKeywordsAmong {} -> Set.singleton Keywords
  Modification.GainCardAbilities _ -> Set.singleton Keywords
  Modification.GainLentKeyword _ -> Set.singleton Keywords
  Modification.GainAbilitiesOfStickers _ -> Set.singleton Keywords
  Modification.LoseAllAbilities _ -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.activatedAbilities, which Aspect has no finer
  -- grain for than Keywords -- Filter.HasActivatedAbility, the atom that
  -- reads it, declares Keywords among its reads. A REGRESSION FENCE rather than
  -- a proved behaviour: no board in the pool makes another effect's affected set
  -- depend on a named removal, so Set.empty here leaves the suite green.
  Modification.LoseNamedAbility _ -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.keywords, which Filter.HasKeyword reads --
  -- the same answer GainKeyword gives above, the removal being the same write. A
  -- REGRESSION FENCE rather than a proved behaviour: no board in the pool makes
  -- another effect's affected set depend on a keyword this arm took away, so
  -- Set.empty here leaves the suite green.
  Modification.LoseKeyword _ -> Set.singleton Keywords
  -- The same write the arm above makes, over a family's worth of keys. A
  -- REGRESSION FENCE rather than a proved behaviour: no board in the pool makes
  -- another effect's affected set depend on a keyword this arm took away.
  Modification.LoseKeywordFamily _ -> Set.singleton Keywords
  Modification.CantHaveKeyword _ -> Set.singleton Keywords
  Modification.SetBasePowerToughness {} -> Set.singleton PowerA
  Modification.ModifyPowerToughness {} -> Set.singleton PowerA
  Modification.SwitchPowerToughness -> Set.singleton PowerA
  -- CR 305.7's strip writes the rules text too, and only the Replace mode strips.
  Modification.LandSubtype mode _ -> case mode of
    ChangeMode.Replace -> Set.fromList [Subtypes, Keywords]
    ChangeMode.InAddition -> Set.singleton Subtypes
  Modification.ChosenSubtype _ mode family -> modificationWrites (chosenSubtypeAs mode family Subtype.Type.Forest)
  Modification.CreatureSubtype {} -> Set.singleton Subtypes
  Modification.AddEverySubtype _ -> Set.singleton Subtypes
  -- The honest answer -- the arm writes PC.subtypes and nothing else, and CR
  -- 205.1a's last sentence is why it writes no card type -- but a regression
  -- fence rather than a proved behaviour: no board in the pool makes another
  -- effect's affected set depend on a subtype this arm took away, so
  -- Set.empty here leaves the suite green too.
  Modification.LoseEverySubtype _ -> Set.singleton Subtypes
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> Set.singleton Subtypes
  -- CR 613.8a: the arm writes PC.subtypes and nothing else. Proved by the
  -- dan-lewis-skips-clues-armed-with-proof-already-made-equipment scenario: Dan
  -- Lewis's "non-Equipment artifacts" depends on Armed with Proof's Equipment.
  Modification.Subtype {} -> Set.singleton Subtypes
  -- The same answer, and a regression fence rather than a proved behaviour: no
  -- board makes an affected set depend on Haunted Plate Mail's removal, which
  -- comes with its becoming a creature, so Dan Lewis's set already excludes it.
  Modification.RemoveSubtype _ -> Set.singleton Subtypes
  Modification.ChangeWord {} -> Set.fromList [Subtypes, Keywords]
  -- Colour words alone, never a subtype.
  Modification.ChosenColorWord -> Set.singleton Keywords
  -- CR 612.5 writes the ability lists and PC.keywords with them, which Aspect
  -- has no finer grain for than Keywords. Not Subtypes: the type line stays
  -- where it was (CR 612.5).
  Modification.ExchangeTextBoxes -> Set.singleton Keywords
  -- Writes PC.names, which no Aspect covers: dependency is within a layer (CR
  -- 613.8a), and no layer-3 effect's affected set reads a name.
  Modification.AddNamesMatching _ -> Set.empty
  Modification.SetName _ -> Set.empty
  Modification.InsertNameWords _ -> Set.empty
  -- CR 612.6 writes the whole card: its type line, colour, keywords and
  -- power. Not Controller, which is layer 2's.
  Modification.HasFullText _ -> Set.fromList [Types, Subtypes, Supertypes, Colors, Keywords, PowerA]
  -- CR 205.1a's set writes BOTH: the card types it replaces, and the subtypes it
  -- strips along with the types that carried them.
  Modification.CardType mode _ -> case mode of
    ChangeMode.InAddition -> Set.singleton Types
    ChangeMode.Replace -> Set.fromList [Types, Subtypes]
  -- The removal writes both for the set's reason, CR 205.1a giving the two one
  -- subtype consequence.
  Modification.LoseCardType _ -> Set.fromList [Types, Subtypes]
  Modification.AddSupertype _ -> Set.singleton Supertypes
  Modification.RemoveSupertype _ -> Set.singleton Supertypes
  Modification.Colors ColorScope.AsCharacteristic _ _ -> Set.singleton Colors
  -- Writes PC.damageColors, which no affected set reads.
  Modification.Colors ColorScope.AsDamageSource _ _ -> Set.empty
  Modification.ChosenColor _ -> Set.singleton Colors
  Modification.SetController _ -> Set.singleton Controller
  Modification.SetControllerToSource _ -> Set.singleton Controller
  -- Writes a rules marker which, like controllerGrants below, has no
  -- dedicated Aspect and no reader inside the layer fold.
  Modification.AssignCombatDamage _ -> Set.singleton Keywords
  -- The sibling above's reason: a rules marker with no Aspect of its own.
  Modification.AssignCombatDamageAs {} -> Set.singleton Keywords
  -- Writes ProjectedCharacteristics.controllerGrants, which Aspect has no
  -- finer grain for than Keywords -- an ability-shaping write with no reader
  -- inside the layer fold at all (Quantity.grantedToController reads it OUTSIDE
  -- CR 613.8a's dependency question, off the finished projection). A
  -- REGRESSION FENCE rather than a proved behaviour: no board in the pool
  -- makes another effect's affected set depend on it.
  Modification.GrantsController _ -> Set.singleton Keywords
  -- Writes PC.tapCounts, GrantsController's reasoning: no reader inside the
  -- layer fold (Parun.Engine.Keyword.tapsCounted reads it off the finished
  -- projection), so a REGRESSION FENCE.
  Modification.TapsCounting {} -> Set.singleton Keywords
  -- Writes PC.intensity, which no Aspect names: no Filter atom reads it.
  Modification.Intensify _ -> Set.empty
  Modification.LoyaltyIsToughness -> Set.singleton Keywords
  -- Writes PC.notesExiled, which no Filter atom reads.
  Modification.NotesExiled -> Set.empty
  -- Writes PC.lethalDamage, which no Filter atom reads.
  Modification.LethalDamage _ -> Set.empty
  -- Writes PC.goadedBy, which Filter.IsGoaded reads and Aspect has no finer
  -- grain for than Keywords.
  Modification.Goaded _ -> Set.singleton Keywords

-- Which aspects a Modification reads -- CR 613.8a clause (b)'s last limb:
-- applying another effect can change "what it does to any of the things it
-- applies to" without touching what it applies to. Four shapes reach it: a
-- quantity (changesMagnitude), a rewrite of the object's own text
-- (changesText), a grant read off other objects (changesGrant) and a subtype
-- given (changesTypes). A new arm of any shape has to be classified here, or the
-- dependency would silently stop being seen.
modificationReads :: Rewrite.Modification -> Set.Set Aspect
modificationReads m = case m of
  Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness p t) -> foldMap quantityReads p <> foldMap quantityReads t
  Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t) -> quantityReads p <> quantityReads t
  Modification.GainKeyword _ -> Set.empty
  -- Carries no Quantity either. It DOES read the receiver's mana cost, which is
  -- printed rather than projected -- no layer writes one, so no Aspect names it
  -- and CR 613.8a's dependency cannot turn on it.
  Modification.GainKeywordAtManaCost _ -> Set.empty
  -- Carries no Quantity of its own; its Filter is read where the slot is matched.
  Modification.GainEnchant _ -> Set.empty
  Modification.LoseEnchant _ -> Set.empty
  Modification.GainCastingPermission _ -> Set.empty
  -- A quoted ability's quantities are read at ITS resolution.
  Modification.GainAbility _ -> Set.empty
  Modification.GainAbilitiesOfSource _ -> Set.empty
  -- Carries no Quantity, but CR 702.1c's grant reads the keywords of the
  -- objects its Filter matches, which layer 6 writes: a removal reaching one
  -- of them changes what this grants (changesGrant).
  Modification.GainKeywordsAmong {} -> Set.singleton Keywords
  -- CR 613.8a: a lend reads its lenders' abilities, which layer 6 writes
  -- (changesGrant).
  Modification.GainCardAbilities _ -> Set.singleton Keywords
  -- A resolving lend's record, read off its lender as it resolved.
  Modification.GainLentKeyword _ -> Set.empty
  -- The objects whose stickers it reads; a sticker itself is no Aspect.
  Modification.GainAbilitiesOfStickers stickered -> filterReads stickered
  Modification.LoseAllAbilities _ -> Set.empty
  -- Carries a name, which is not a Quantity: a grant and a removal of one
  -- ability are independent, the later winning (CR 613.9's first example).
  -- Parun.ActivateSpec's "CR 602.5c two Gliding Licids give the Locus two
  -- once-each-turn animate abilities" proves it.
  Modification.LoseNamedAbility _ -> Set.empty
  -- Carries a Keyword, whose own Filter is read where the keyword is matched.
  Modification.LoseKeyword _ -> Set.empty
  -- Carries a payload-free family, so there is no Filter here to read anything.
  Modification.LoseKeywordFamily _ -> Set.empty
  Modification.CantHaveKeyword _ -> Set.empty
  Modification.SwitchPowerToughness -> Set.empty
  -- Carries no Quantity, but the text boxes it took had the word changes older
  -- than it (changesText) -- the keywords and ability lists exchangeTextBoxFrom
  -- moves, which Aspect has no finer grain for than Keywords. Not Subtypes: CR
  -- 612.5 exchanges the RULES TEXT, so the type line stays. The edge to such a
  -- change is normally MUTUAL, the exchange replacing the whole text box of both
  -- objects in its frozen set, and CR 613.8b hands a dependency loop straight
  -- back to CR 613.7's timestamp order.
  --
  -- A REGRESSION FENCE rather than a proved behaviour: the one-way board in
  -- Parun.ProjectionSpec's "CR 613.8b a text change waits for the exchange that
  -- gives it a word" turns on the text change's reads instead, the exchange
  -- being the effect that is depended ON there, so Set.empty here leaves the
  -- suite green.
  Modification.ExchangeTextBoxes -> Set.singleton Keywords
  -- Its filter is put to card faces outside the fold, never to this object.
  Modification.AddNamesMatching _ -> Set.empty
  Modification.SetName _ -> Set.empty
  Modification.InsertNameWords _ -> Set.empty
  -- Reads a graveyard card's copiable values, never this object.
  Modification.HasFullText _ -> Set.empty
  -- Carries no Quantity: two bare markers.
  Modification.AssignCombatDamage _ -> Set.empty
  Modification.AssignCombatDamageAs {} -> Set.empty
  Modification.GrantsController _ -> Set.empty
  Modification.TapsCounting {} -> Set.empty
  Modification.Intensify n -> quantityReads n
  Modification.LoyaltyIsToughness -> Set.empty
  Modification.NotesExiled -> Set.empty
  Modification.LethalDamage _ -> Set.empty
  Modification.Goaded _ -> Set.empty
  -- CR 205.3d: whether the object gains the subtype turns on its card types
  -- (changesTypes). So for every arm below that gives one.
  Modification.LandSubtype {} -> Set.singleton Types
  Modification.ChosenSubtype {} -> Set.singleton Types
  Modification.CreatureSubtype {} -> Set.singleton Types
  Modification.AddEverySubtype _ -> Set.singleton Types
  Modification.LoseEverySubtype _ -> Set.empty
  -- The exiled card's subtypes too, and what the filter picking it reads:
  -- Maskwood Nexus's set reaches a card in exile.
  Modification.SetCreatureSubtypesOfLastCardExiledWith criterion -> Set.fromList [Types, Subtypes] <> filterReads criterion
  Modification.Subtype {} -> Set.singleton Types
  Modification.RemoveSubtype _ -> Set.empty
  -- Carries no Quantity, but CR 612.1's rewrite reads the object's own text:
  -- the words it replaces are in the very aspects it writes, so an earlier
  -- layer-3 effect can put the word there or take it away. Proved by
  -- Parun.ProjectionSpec's "CR 613.8b an earlier text change waits for the later
  -- one it depends on".
  Modification.ChangeWord {} -> Set.fromList [Subtypes, Keywords]
  Modification.ChosenColorWord -> Set.singleton Keywords
  Modification.CardType {} -> Set.empty
  Modification.LoseCardType _ -> Set.empty
  Modification.AddSupertype _ -> Set.empty
  Modification.RemoveSupertype _ -> Set.empty
  Modification.Colors {} -> Set.empty
  Modification.ChosenColor _ -> Set.empty
  Modification.SetController _ -> Set.empty
  Modification.SetControllerToSource _ -> Set.empty

-- Which aspects evaluating a Quantity reads off a projection -- filterReads for
-- the OTHER half of a P/T modification, and exhaustive for the same reason.
-- Everything not listed reads nothing a Modification writes.
--
-- Over-declaring is the safe direction: this is only a SCREEN, and the
-- dependency itself is settled by re-evaluating the modification (see
-- projectDeciding's resolve).
--
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
quantityReads :: Quantity.Type.Quantity -> Set.Set Aspect
quantityReads q = case q of
  Quantity.Type.Count c -> filterReads (Count.Type.filter c) <> aggregationReads (Count.Type.aggregation c)
  Quantity.Type.Measure measure -> measureReads measure
  -- Intensity is not a characteristic, so no Aspect names it.
  Quantity.Type.Intensity -> Set.empty
  -- CR 707.2: a mana cost is copiable, ManaValue's reason.
  Quantity.Type.ManaSymbolCount _ -> Set.empty
  -- Reads whichever of power and toughness the substitution picks, so it reads
  -- PowerA exactly as either Measure does above.
  Quantity.Type.StationMeasure -> Set.singleton PowerA
  -- Reads each permanent's controller and its controllerGrants, which
  -- GrantsController's write declares as Keywords.
  Quantity.Type.ControllerGranted _ -> Set.fromList [Controller, Keywords]
  Quantity.Type.Arithmetic arithmetic -> foldMap quantityReads arithmetic
  Quantity.Type.AtMost atMost -> foldMap quantityReads atMost
  Quantity.Type.AgainstSlot (AgainstSlot.MkAgainstSlot _ a) -> quantityReads a
  -- AgainstSlot's answer: the payload is what reads an aspect, off CR 607.2a's
  -- linked cards rather than off a slot. Over-declaring is the safe direction
  -- here, so the payload's reads are reported even though the cards it reads
  -- them off are in exile and no modification this screen guards writes there.
  Quantity.Type.AgainstExiledPile a -> quantityReads (AgainstExiledPile.quantity a)
  Quantity.Type.AgainstLastCardExiledWith l -> quantityReads (AgainstLastCardExiledWith.quantity l)
  Quantity.Type.Literal _ -> Set.empty
  Quantity.Type.InSlot _ -> Set.empty
  Quantity.Type.Share _ -> Set.empty
  -- InSlot's answer: a binding is not a projected aspect, so neither half of the
  -- slot reads one.
  Quantity.Type.WasBound _ -> Set.empty
  Quantity.Type.BoundCount _ -> Set.empty
  Quantity.Type.UniqueVowelsOnSticker _ -> Set.empty
  Quantity.Type.VotesReceived _ -> Set.empty
  Quantity.Type.Star -> Set.empty
  Quantity.Type.ManaCount _ -> Set.empty
  Quantity.Type.LifeTotal _ -> Set.empty
  Quantity.Type.StartingLifeTotal _ -> Set.empty
  Quantity.Type.StartingDeckSize _ -> Set.empty
  Quantity.Type.Speed _ -> Set.empty
  Quantity.Type.IsMonarch _ -> Set.empty
  Quantity.Type.Boons _ -> Set.empty
  Quantity.Type.HasDaytime _ -> Set.empty
  -- Reads Player.designations, which no Modification writes, so CR 613.8a's
  -- dependency cannot turn on it.
  Quantity.Type.HasPlayerDesignation {} -> Set.empty
  -- Reads Player.eventTeam, which nothing writes in a game.
  Quantity.Type.OnEventTeam {} -> Set.empty
  Quantity.Type.IsStartingPlayer _ -> Set.empty
  Quantity.Type.IsActivePlayer _ -> Set.empty
  Quantity.Type.TurnsBegun {} -> Set.empty
  Quantity.Type.TurnIs _ -> Set.empty
  Quantity.Type.PlayerCounters {} -> Set.empty
  -- CR 700.5 reads three things off each permanent -- who controls it (layer 2),
  -- its mana cost and its copiable player abilities (CR 700.5a). Only the first
  -- is an Aspect: no Modification writes the other two, so CR 613.8a's
  -- dependency cannot turn on them.
  Quantity.Type.Devotion {} -> Set.singleton Controller
  -- CR 700.8 reads who controls each permanent and whether it is a creature of
  -- one of four creature types.
  Quantity.Type.PartySize _ -> Set.fromList [Controller, Types, Subtypes]
  Quantity.Type.ObjectCounters _ -> Set.empty
  Quantity.Type.ObjectCountersOfAnyKind -> Set.empty
  Quantity.Type.CountersMovedThisTurn {} -> Set.empty
  Quantity.Type.LettersOnNameStickers _ -> Set.empty
  Quantity.Type.NameStickers _ -> Set.empty
  Quantity.Type.PowerOfStickers -> Set.empty
  Quantity.Type.ToughnessOfStickers -> Set.empty
  Quantity.Type.HasDesignation _ -> Set.empty
  Quantity.Type.DesignationValue _ -> Set.empty
  Quantity.Type.StoredResultsOfSameValue -> Set.empty
  Quantity.Type.ItsDieResult -> Set.empty
  Quantity.Type.ClassLevel -> Set.empty
  Quantity.Type.WasForetold -> Set.empty
  Quantity.Type.TributeWasPaid -> Set.empty
  Quantity.Type.TimesPaid _ -> Set.empty
  Quantity.Type.CastUsing _ -> Set.empty
  Quantity.Type.TagWasSpent {} -> Set.empty
  Quantity.Type.TagWasSpentOfOwnColor {} -> Set.empty
  Quantity.Type.ChosenColorsItIs -> Set.empty
  Quantity.Type.ChosenSubtypes -> Set.empty
  Quantity.Type.ChosenNumber _ -> Set.empty
  Quantity.Type.NotedNumber _ -> Set.empty
  Quantity.Type.ManaSpent _ -> Set.empty
  Quantity.Type.WasToken -> Set.empty
  Quantity.Type.WasAttacking _ -> Set.empty
  Quantity.Type.WasBlocking _ -> Set.empty
  Quantity.Type.WasBlockedThisTurn -> Set.empty
  Quantity.Type.Convokers -> Set.empty
  Quantity.Type.ControlGained _ _ -> Set.empty
  Quantity.Type.PlayedBy _ -> Set.empty
  Quantity.Type.DamageDealtThisTurn _ -> Set.empty
  Quantity.Type.OpponentsAttacked _ _ -> Set.empty
  Quantity.Type.AttackersDeclaredThisTurn _ -> Set.empty
  Quantity.Type.AttackersDeclaredThisCombat -> Set.empty
  Quantity.Type.DeclaredDuring {} -> Set.empty
  Quantity.Type.AttackersInTheirLastTurn _ _ -> Set.empty
  Quantity.Type.Tallied _ _ -> Set.empty
  Quantity.Type.LifeChanged _ -> Set.empty
  Quantity.Type.PlayersDealtDamage _ -> Set.empty
  Quantity.Type.DamageDealtToPlayersThisTurn _ -> Set.empty
  Quantity.Type.SpellsCast _ -> Set.empty
  Quantity.Type.TimesHappened _ -> Set.empty
  -- Its Filter asks a past activation's snapshot, never a projection.
  Quantity.Type.ActivationsThisTurn _ -> Set.empty
  -- The log names no aspect; the total is read like any term.
  Quantity.Type.RollTotalsThisTurn tally -> quantityReads (RollTotalsThisTurn.total tally)
  Quantity.Type.PermanentsDiedThisTurn -> Set.empty
  Quantity.Type.DamagePreventedThisWay -> Set.empty
  Quantity.Type.CardsExiledWithSource -> Set.empty
  Quantity.Type.SpellsCastUsingThisTurn _ -> Set.empty
  Quantity.Type.InstructedThisTurn _ -> Set.empty
  Quantity.Type.PhasesBegunThisTurn _ -> Set.empty
  Quantity.Type.SubgamesThisMatch -> Set.empty
  Quantity.Type.Recorded _ _ -> Set.empty
  -- CR 903.4a: read off the printed cards, which no layer writes.
  Quantity.Type.CommanderColors _ -> Set.empty
  Quantity.Type.CompletedDungeon {} -> Set.empty
  Quantity.Type.DraftNotes {} -> Set.empty
  Quantity.Type.EnteredThisTurn -> Set.empty
  Quantity.Type.PlaneswalkedTo _ -> Set.empty
  Quantity.Type.EnteredFrom _ -> Set.empty
  Quantity.Type.WasCastFrom _ -> Set.empty
  -- CR 601.2i: frozen as the spell became cast, so no projection changes it.
  Quantity.Type.AsCast _ -> Set.empty
  Quantity.Type.BlockersBeyond _ -> Set.empty

-- What an Aggregation reads off each member the Filter kept. Distinct card types
-- is CR 208.2a's fold over card types (layer 4); Greatest reads its Quantity's.
aggregationReads :: Aggregation.Aggregation Quantity.Type.Quantity -> Set.Set Aspect
aggregationReads a = case a of
  Aggregation.Members -> Set.empty
  Aggregation.Distinct DistinctOf.CardTypes -> Set.singleton Types
  Aggregation.Distinct DistinctOf.CardTypesShared -> Set.singleton Types
  Aggregation.Distinct DistinctOf.PermanentTypes -> Set.singleton Types
  Aggregation.Distinct DistinctOf.Colors -> Set.singleton Colors
  Aggregation.Distinct DistinctOf.ColorSets -> Set.singleton Colors
  Aggregation.Distinct DistinctOf.BasicLandTypes -> Set.singleton Subtypes
  Aggregation.Distinct DistinctOf.NonbasicLandTypes -> Set.singleton Subtypes
  Aggregation.Distinct DistinctOf.CreatureTypes -> Set.singleton Subtypes
  -- measureReads' reason: no Modification writes a mana cost.
  Aggregation.Distinct DistinctOf.ManaValues -> Set.empty
  Aggregation.Distinct DistinctOf.ManaCosts -> Set.empty
  Aggregation.Distinct DistinctOf.Powers -> Set.singleton PowerA
  Aggregation.Distinct DistinctOf.PlaneswalkerTypes -> Set.singleton Subtypes
  -- CR 109.3 lists no counters among the characteristics, HasCounters' reason.
  Aggregation.Distinct DistinctOf.CounterKinds -> Set.empty
  -- CR 201.1's names have no Aspect, HasName's reason in filterReads.
  Aggregation.Distinct DistinctOf.Names -> Set.empty
  Aggregation.MostSharing trait -> traitReads trait
  -- CR 201.1's names have no Aspect, HasName's reason in filterReads.
  Aggregation.DistinctNames -> Set.empty
  Aggregation.Greatest q -> quantityReads q
  Aggregation.Total q -> quantityReads q

-- What could move `c`'s affected set -- Nothing when nothing can. A TheseObjects
-- set names ids (CR 611.2c) and an Attached one reads its source's attachment
-- (CR 303.4m), neither of which a modification writes; and a filter reading no
-- projected aspect has nothing to change. CR 613.6's memo is a third, per object
-- and so kept in the fold.
movableAspects :: Gathered -> Maybe (Set.Set Aspect)
movableAspects c =
  let moved aspects = if Set.null aspects then Nothing else Just aspects
      readsOf = moved . filterReads
   in case gAffected c of
        Affected.TheseObjects _ -> Nothing
        Affected.Attached -> Nothing
        Affected.Matching f -> readsOf f
        Affected.MatchingAnywhere f -> readsOf f
        Affected.MatchingOffBattlefield f _ amount -> moved (filterReads f <> foldMap quantityReads amount)
        -- Always movable, whatever the filter reads: the set is narrowed by WHO
        -- CONTROLS each candidate, and layer 2 writes Controller (CR 613.1b).
        Affected.AttachedPlayerControls f -> Just (Set.insert Controller (filterReads f))
        -- Names nothing to move (affectsWith).
        Affected.PlayedThisWay _ -> Nothing

-- Could anything in this one's layer, which writes `written`, move its affected
-- set? movesSet's own screen, asked of the whole layer, so a layer of anthems,
-- which writes power and reads none, stays off `resolve`. A CDA's set
-- (gDefining) still counts: CR 613.3's tier is resolve's.
staticallyMovable :: Set.Set Aspect -> Gathered -> Bool
staticallyMovable written c = gDefining c || maybe False (not . Set.disjoint written) (movableAspects c)

-- The aspects an object's own characteristic-defining abilities write as `lyr`
-- begins (projectDecidingFrom's seedFor), which the layers below it do not show:
-- a set reading another object's needs `resolve`'s running board.
-- A REGRESSION FENCE: Set.empty throughout leaves Parun.ProjectionSpec and the
-- cr-613 scenarios green (2026-12-24).
seedWrites :: Layer.Layer -> Set.Set Aspect
seedWrites lyr = case lyr of
  Layer.Type -> Set.singleton Subtypes
  Layer.Color -> Set.singleton Colors
  Layer.CharacteristicPT -> Set.singleton PowerA
  _ -> Set.empty

-- The only objects `c`'s affected set can ever hold, where it names them without
-- reading a projection: a TheseObjects set's ids (CR 611.2c), and the source
-- alone for a filter one of whose conjuncts is IsSource.
reachOnly :: Gathered -> Maybe (Set.Set ObjectId.ObjectId)
reachOnly c =
  let pinsSource f = case f of
        Filter.Type.IsSource -> True
        Filter.Type.And fs -> Foldable.any pinsSource fs
        _ -> False
      pinned f = if pinsSource f then Just (Set.singleton (gSource c)) else Nothing
   in case gAffected c of
        Affected.TheseObjects s -> Just s
        Affected.Matching f -> pinned f
        Affected.MatchingAnywhere f -> pinned f
        Affected.MatchingOffBattlefield f _ _ -> pinned f
        Affected.Attached -> Nothing
        Affected.AttachedPlayerControls _ -> Nothing
        Affected.PlayedThisWay _ -> Nothing

-- The aspects one effect's parts at a layer write, and the aspects their
-- quantities read. Both halves of CR 613.8a's clause (b) are asked of the whole
-- unit, that being CR 613.8's own unit -- see effectUnits below.
unitWrites :: NonEmpty.NonEmpty Gathered -> Set.Set Aspect
unitWrites = foldMap (modificationWrites . gModification)

unitReads :: NonEmpty.NonEmpty Gathered -> Set.Set Aspect
unitReads = foldMap (modificationReads . gModification)

-- CR 613.8's unit is an EFFECT, not a modification, and CR 613.6 calls one
-- ability's modifications the parts of that effect. gatherStatic emits one
-- ability's parts contiguously and keys them alike, and filtering by layer
-- preserves that order, so adjacency finds a unit. A Nothing key is always a
-- unit of one.
effectUnits :: [Gathered] -> [NonEmpty.NonEmpty Gathered]
effectUnits =
  let sameEffect a b = case (gEffect a, gEffect b) of
        (Just x, Just y) -> x == y
        _ -> False
   in NonEmpty.groupBy sameEffect

-- One effect, as CR 613.8's ordering asks about it: everything the dependency
-- scan needs, lifted off whatever produces it. Two shapes reach it -- a card
-- effect's parts at this layer, and an object's own P/T-defining ability at
-- layer 7a -- because CR 613.8a's clause (c) admits a dependency between two
-- characteristic-defining abilities, and a CDA is not a Gathered candidate
-- (applyCharacteristicPT says why).
--
-- Clause (c)'s other half is uDefining: `resolve` orders a layer's CDAs among
-- themselves before any other unit (CR 613.3), so no dependency crosses the two.
data Unit = MkUnit
  { -- CR 613.6's memo key; Nothing for a CDA, whose affected set is a fixed id.
    uEffect :: !(Maybe (ObjectId.ObjectId, Natural.Type.Natural)),
    uSource :: ObjectId.ObjectId,
    uAffected :: Affected.Affected,
    -- CR 613.7a: a CDA takes the timestamp of the object it is on (CR 604.3).
    uTimestamp :: Timestamp.Timestamp,
    -- CR 613.3: from a characteristic-defining ability (gDefining).
    uDefining :: Bool,
    -- CR 122.1: from a counter (gCounter).
    uCounter :: Bool,
    -- CR 305.7: does it set a land's subtype, and is it one a set can stop from
    -- starting in this layer?
    uSetsLand :: Bool,
    uStrippable :: Bool,
    -- gOrder.
    uOrder :: Maybe Int,
    uReads :: Set.Set Aspect,
    uWrites :: Set.Set Aspect,
    uMovable :: Maybe (Set.Set Aspect),
    -- CR 613.8a's exact test between two CR 612 word swaps: the swap this
    -- unit makes, when it makes one.
    uWordSwap :: Maybe (TextWord.TextWord, TextWord.TextWord),
    -- CR 612.5: does it put on each object a text box it took as it began?
    uTookText :: Bool,
    -- grantSources, of every part.
    uGrantSources :: Maybe [GrantSource],
    -- The Lenders are the lent-from objects as the order has left them; see
    -- applyUnit.
    uApply :: Count.ViewOf -> Lenders -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
  }

-- The objects one part of an effect reads abilities off, for changesGrant's
-- screen.
data GrantSource = MkGrantSource
  { -- What its Filter reads of each.
    sourceReads :: Set.Set Aspect,
    -- Every object it could read, before the Filter is asked.
    sourceLenders :: Set.Set ObjectId.ObjectId,
    -- Does the Filter admit this lender, for this receiver? The receiver itself
    -- is not left out, which only costs the comparison.
    sourceAdmits :: Count.ViewOf -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
  }

-- Where a gathered part reads the abilities it grants: none for one reading no
-- Keywords, and Nothing for one whose objects are not named here.
grantSources :: GameState.GameState -> Gathered -> Maybe [GrantSource]
grantSources gs c =
  let source criterion lenders =
        MkGrantSource
          { sourceReads = filterReads criterion,
            sourceLenders = Set.fromList lenders,
            sourceAdmits = \viewOf receiver lender -> maybe False (\view -> Filter.matches (modificationContext viewOf (gSource c) gs receiver) view criterion) (viewOf lender)
          }
   in case gModification c of
        Modification.GainKeywordsAmong _ from among -> Just [source among (keywordHolders from (gSource c) gs)]
        Modification.GainCardAbilities lend -> Just [source (CardAbilities.cards lend) (snd (lendersFrom (CardAbilities.from lend) (gSource c) gs))]
        m | Set.member Keywords (modificationReads m) -> Nothing
        _ -> Just []

-- What `resolve` did in layer 4: the units it applied, by position and in order,
-- and the board it left. landTypesSettled's record.
data TypeWalk = MkTypeWalk
  { walkOrder :: [Int],
    walkBoard :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics
  }

-- CR 613.8a: another object's characteristics as the layer being folded has so
-- far left them, where the fold is tracking that object -- Nothing where it is
-- not, and the caller falls back to its text.
type Lenders = ObjectId.ObjectId -> Maybe PC.ProjectedCharacteristics

-- CR 612.5: is this an exchange of text boxes?
exchangesText :: Rewrite.Modification -> Bool
exchangesText m = case m of
  Modification.ExchangeTextBoxes -> True
  _ -> False

-- Which aspects a P/T-defining ability's two quantities read -- modificationReads
-- for CR 613.4a's sublayer, and over-declaring for the same reason.
definingReads :: CharacteristicPT.CharacteristicPT -> Set.Set Aspect
definingReads cda = quantityReads (CharacteristicPT.power cda) <> quantityReads (CharacteristicPT.toughness cda)

-- CR 613: apply continuous effects layer by layer, ascending. Within a layer, CR
-- 613.8's dependency ordering falling back to CR 613.7 timestamp order. CR
-- 613.8's EXISTENCE dependency is asked there in layer 4 alone (CR 305.7), and
-- by layerSixGate for layer 6. design.md section 2.5.
project :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
project oid gs = projectFrom (gather gs) oid gs

-- | CR 701.20a / 701.20e: what revealing `oid`, or looking at it, shows on
-- this board -- `project`, but a face-down object's as the card it is (CR
-- 701.20a): face up, since CR 708.2's substitution is its face-down status, and
-- under no copy effect, stored (Game.supersedeStoredCopies) or stamped
-- (Binding.withoutCopyEffect), since a copy effect changes the permanent and
-- never the card. A counterfactual board, as Projection.View's
-- copiableCharacteristicsFaceUp; Game.withFacing turns a merged permanent's
-- components with it (CR 731.2f). A token's, a copy's or a merge's own values
-- are no copy effect's (CR 111.3, 731.2a), so they stay -- a merge's as read
-- with the copy effects its sides had left out. A card exiled face down shows
-- the card too (CR 406.3), on a board where it is not.
--
-- data/scenarios/visibility proves each road: the CR 708.10 Cytoshape case the
-- stored one, the CR 701.20a Clone case the stamped one, the CR 111.3 token
-- cases the kept own values, and the CR 731.2a Clone case a merge's over an
-- earlier stamp.
-- data/scenarios/mutate/cr-731-2a-a-face-down-pile-infinite-reflection-made-a-copy-is-revealed-with-its-.json
-- proves a merge's under a later one.
projectShown :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectShown oid gs = project oid (shownBoard oid gs)

-- | The counterfactual board projectShown reads `oid` on, and the board itself
-- where `oid` is neither face down nor exiled face down.
shownBoard :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
shownBoard oid gs = case Game.lookupObject oid gs of
  Just obj
    | Object.exiledFaceDown obj ->
        gs {GameState.objects = Map.insert oid obj {Object.exiledFaceDown = False} (GameState.objects gs)}
    | Facing.isFaceDown (Object.facing obj) ->
        let card = (Game.withFacing Facing.FaceUp obj) {Object.bindings = Binding.withoutCopyEffect (Object.bindings obj)}
         in Game.supersedeStoredCopies (Set.singleton oid) gs {GameState.objects = Map.insert oid card (GameState.objects gs)}
  _ -> gs

-- | One object as it stands on this board, through the projection; Nothing
-- where it does not exist.
objectSnapshot :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectSnapshot.ObjectSnapshot
objectSnapshot oid gs = objectSnapshotFrom (gather gs) oid gs

-- objectSnapshot against a gather of the same `gs` the caller already took.
objectSnapshotFrom :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectSnapshot.ObjectSnapshot
objectSnapshotFrom cands oid gs =
  let pc = projectFrom cands oid gs
   in fmap
        ( \o ->
            ObjectSnapshot.MkObjectSnapshot
              { ObjectSnapshot.object = oid,
                ObjectSnapshot.characteristics = pc,
                ObjectSnapshot.controller = View.controllerOf oid gs,
                ObjectSnapshot.owner = Object.owner o,
                ObjectSnapshot.zone = Object.zone o,
                ObjectSnapshot.home = Vanguard.homeZoneOf oid gs,
                ObjectSnapshot.lapsedGrants = View.lapsedGrantsOf (fullView gs) pc oid gs
              }
        )
        (Game.lookupObject oid gs)

-- CR 613.4a layer 7a: apply the object's own characteristic-defining P/T
-- ability, read from the PARTIAL projection (post-layer-6) so LoseAllAbilities
-- can strip it first, and evaluated against the current state.
--
-- Not a gathered candidate: gather runs BEFORE the fold and has no partial to
-- read, and layer 6 is what decides whether the object still HAS the ability;
-- CR 604.3 / 208.2a make a CDA function in all zones while gather walks the
-- battlefield only; and this one is DYNAMIC, CR 707.2 making a copy recompute
-- from the printed text rather than freeze a number into Binding.copy at entry.
-- So it is built into a Unit inside the fold instead, where a partial and a
-- timestamp are both to hand.
--
-- The VIEW decides whether CR 613.8a's clause (c) is honoured. Handed the
-- layer-bounded view, a count reads the printed value of a characteristic
-- another CDA defines at this same sublayer; handed `resolve`'s running board,
-- it reads the defined one. projectDeciding takes the second whenever this
-- object's own CDA can tell them apart (definingMovable) and the first
-- otherwise, that being almost every projection.
--
-- Quantity.determine rather than setPT, because CR 208.2a makes a CDA always
-- produce a number: a creature whose CDA cannot be determined is a 0/0 that CR
-- 704.5f buries.
--
-- CR 604.3a(3): a CDA affects no other object, so the Filter.Context is the
-- object's OWN controller, not the source's (CR 109.5).
--
-- Its slot objects are the object's own bindings' (SourceContext.staticContext)
-- -- Wood Elemental's Binding.sacrificedAsEntered -- and its source slot,
-- through which Entropic Specter reads the player it chose.
--
-- Parun.ProjectionSpec's "CR 613.8a a P/T-defining ability reads the power
-- another one defines" is what proves clause (c) reaches this sublayer, and its
-- CR 613.8b sibling what proves the loop falls back to timestamp order.
applyCharacteristicPT :: Count.ViewOf -> GameState.GameState -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applyCharacteristicPT viewOf gs oid pc = case PC.characteristicPT pc of
  Nothing -> pc
  Just cda ->
    let context = SourceContext.staticContext viewOf gs (View.controllerOf oid gs) oid
     in pc
          { PC.power = Just (Quantity.determine viewOf context gs oid (CharacteristicPT.power cda)),
            PC.toughness = Just (Quantity.determine viewOf context gs oid (CharacteristicPT.toughness cda))
          }

-- projectDeciding with the decision memo dropped. `admits` is bound before `oid`
-- so the candidate-only work inside the fold is shared across a board sweep.
projectWith :: (Layer.Layer -> Bool) -> [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectWith admits cands =
  let forObject = projectDeciding admits cands
   in \oid gs -> fst (forObject oid gs)

-- Project one object against a PRECOMBINED candidate list, applying only the
-- layers the predicate admits. CR 613.1 applies layers in order and Layer's
-- derived Ord IS that order, so `(< bound)` is exactly the layers before this
-- one.
--
-- The bound exists for counting: a Count evaluated while layer L is being
-- applied sees `< L`, so one encountered inside that fold sees `< K` for some
-- K < L. The bound strictly decreases and Layer is finite, so the nesting
-- terminates. Where a layer holds a writer of an aspect something there counts,
-- CR 613.8a's clause (b) makes the two dependent and the layer goes through
-- `resolve`, which reads the running board instead of re-projecting.
--
-- Returns CR 613.6's decision memo beside the characteristics: it is settled in
-- here and cannot be re-derived from a layer-bounded view without contradicting
-- either CR 613.6 or CR 613.7/613.8.
projectDeciding :: (Layer.Layer -> Bool) -> [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> (PC.ProjectedCharacteristics, Map.Map (ObjectId.ObjectId, Natural.Type.Natural) Bool)
projectDeciding admits cands =
  let forObject = projectDecidingFrom View.controlGrants noncreaturePT View.copiableCharacteristics admits cands
   in \oid gs -> Bifunctor.second fst (forObject oid gs)

-- CR 612.1: an object's own text box -- its copiable values while it exists,
-- and CR 608.2h's record of them once it has left.
textBoxSeed :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
textBoxSeed oid gs = maybe (View.copiableCharacteristics oid gs) LastKnown.copiable (Game.lastKnownOf oid gs)

-- projectDeciding with its closing gate and its CR 613.2c seed named: `snapshot`
-- departs from the gate, and printedTextOf from copiableCharacteristics. `grantsOf`
-- is View.controlGrants, or the list a caller already holds for this `gs`. The
-- TypeWalk is Nothing where layer 4 held nothing `resolve` could reorder.
projectDecidingFrom :: (GameState.GameState -> [View.ControlGrant]) -> (ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics) -> (ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics) -> (Layer.Layer -> Bool) -> [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> (PC.ProjectedCharacteristics, (Map.Map (ObjectId.ObjectId, Natural.Type.Natural) Bool, Maybe TypeWalk))
-- Candidates-in, then a worker taking the object: everything derived from the
-- candidate list alone is bound before `oid`, so projectAll shares it.
projectDecidingFrom grantsOf finish seedOf admits cands =
  let -- Layers 4, 5 and 7a are always visited, even with no gathered effect there:
      -- an object's own CDAs are not gathered candidates.
      layers = filter admits (Set.toAscList (Set.insert Layer.Type (Set.insert Layer.Color (Set.insert Layer.CharacteristicPT (Set.fromList (fmap gLayer cands))))))
      -- CR 208.4b: base power and toughness are what the layers through 7b
      -- leave, so the fold stamps them between the two halves. A projection
      -- bounded below 7c stamps its own numbers, which is that bound's answer.
      (throughSetPT, fromModify) = span (< Layer.ModifyPT) layers
      -- The layers CR 613.8 could reorder anything in: those holding an effect
      -- whose affected set something in that layer can move, and those holding
      -- an effect whose MAGNITUDE another can move. Deliberately coarser than
      -- the fold's own test, so it over-admits -- costing the general path,
      -- never a different answer.
      movableLayers = Set.unions [Set.fromList (fmap gLayer (filter movedInItsLayer cands)), countingLayers, if stripping then Set.singleton Layer.Type else Set.empty]
      movedInItsLayer c = staticallyMovable (writtenAt (gLayer c) <> seedWrites (gLayer c)) c
      -- CR 305.7 / 613.8a: could a land-subtype set end an ability here before it
      -- starts? Not once landTypesSettled has answered and ordered layer 4.
      stripping = Foldable.any (\c -> setsLandSubtype (gModification c) && Maybe.isNothing (gOrder c)) cands && Foldable.any strippable cands
      -- CR 613.8a clause (b)'s "what it does to" limb, screened statically: a
      -- layer holding an effect whose quantities read an aspect that same layer
      -- writes. Same-layer is the whole of it -- a count reading only EARLIER
      -- layers is answered exactly by the bounded view. Over-admits harmlessly.
      countingLayers = Set.fromList (fmap gLayer (filter countsItsOwnLayer cands))
      writesByLayer = Map.fromListWith Set.union (fmap (\c -> (gLayer c, modificationWrites (gModification c))) cands)
      writtenAt lyr = Map.findWithDefault Set.empty lyr writesByLayer
      -- A lender no effect of this layer reaches, which has its text alone.
      textAt gs o = fst (projectDecidingFrom grantsOf noncreaturePT textBoxSeed (<= Layer.Text) cands o gs)
      countsItsOwnLayer c = not (Set.disjoint (modificationReads (gModification c)) (writtenAt (gLayer c)))
      -- A layer's candidates that can reach one object, in `cands` order (the
      -- key): one whose set names its objects outright (reachOnly) is filed
      -- under each of them, every other one under all. A candidate filed
      -- elsewhere never applies to the object, so skipping it answers the same,
      -- and spares asking n Kird Apes' sets of each of n objects.
      indexed = zip [0 :: Int ..] cands
      openAt = Map.fromListWith Map.union (fmap (\(i, c) -> (gLayer c, Map.singleton i c)) (filter (Maybe.isNothing . reachOnly . snd) indexed))
      namedAt =
        Map.fromListWith
          (Map.unionWith Map.union)
          ( do
              (i, c) <- indexed
              Just os <- [reachOnly c]
              o <- Set.toList os
              pure (gLayer c, Map.singleton o (Map.singleton i c))
          )
      reaching lyr o = Map.elems (Map.union (Map.findWithDefault Map.empty lyr openAt) (Map.findWithDefault Map.empty o (Map.findWithDefault Map.empty lyr namedAt)))
      forObject oid gs =
        let -- One grant walk per projected object, shared by every affected-set
            -- decision and every peer view and snapshot the fold takes for it,
            -- and none where the caller holds one already. A thunk, so an
            -- object no effect is asked about pays nothing.
            grants = grantsOf gs
            applyLayer (partial, (decided, walked)) lyr =
              let -- This layer's candidates, shared by the three readers below that
                  -- ask for them.
                  here = filter (\c -> gLayer c == lyr) cands
                  -- What a Count sees when nothing at this layer can move it: the
                  -- layers strictly below (CR 613.1).
                  bounded = viewUpToGiven grants lyr cands gs
                  -- CR 613.3: characteristic-defining abilities first, within the
                  -- layer they define -- subtype 4, colour 5, P/T 7a. Taken per
                  -- OBJECT, as the dependency scan seeds every snapshot the same.
                  --
                  -- The 7a arm is the CHEAP reading of CR 613.4a, sound only while
                  -- no CDA here can read what another defines: `resolve` applies
                  -- the CDAs as ordinary units instead when definingMovable says
                  -- one can.
                  seedFor o p = case lyr of
                    Layer.Type -> applySubtypeDefining p
                    Layer.Color -> applyColorDefining gs o p
                    Layer.CharacteristicPT | not definingMovable -> applyCharacteristicPT bounded gs o p
                    _ -> p
                  -- CR 208.5 on the PROJECTED object's own running partial, at the
                  -- same sublayer gate viewOfBoard and viewUpTo read it through: a
                  -- creature whose only source of a P/T value CR 305.7 stripped is a
                  -- 0 from layer 7b on, so CR 613.4c's modification has something to
                  -- add to instead of being discarded (addPT's Nothing arm). Nothing
                  -- in rule 613 makes a layer-7c modification skip such a creature.
                  --
                  -- Substituting into the accumulator rather than at each reader is
                  -- what makes the object agree with itself: the final noValuePT
                  -- would otherwise answer 0 for a creature the fold had already
                  -- thrown a modification away for.
                  --
                  -- The SUBLAYER GATE here is a regression fence, not a proven
                  -- behaviour: seedFor has already run applyCharacteristicPT by the
                  -- time layer 7a reaches this, so widening the bound to noValueAt
                  -- Layer.SwitchPT -- substituting from layer 4 on -- left the whole
                  -- suite green (2026-08-27). It is `lyr` so that the accumulator
                  -- and the two views that read it (viewUpTo, viewOfBoard) cannot
                  -- drift on the same question. The substitution ITSELF is proved by
                  -- Parun.PowerToughnessSpec's Glorious Anthem case.
                  seeded = noValueAt lyr (seedFor oid partial)
                  -- `seeded` as appliesTo judges a partial, for the branch below
                  -- where nothing is movable.
                  gatedSeed = noncreaturePT oid gs seeded
                  -- CR 613.6: the affected set is asked ONCE per effect, at the
                  -- lowest layer it reaches, and remembered for its other layers.
                  -- Object-parameterised, like applyUnit and applyOne below: the
                  -- dependency scan asks all three about every object.
                  --
                  -- VIEW-parameterised for the same reason applyUnit is. The
                  -- candidate's own characteristics arrive as `pc`, but a filter
                  -- reading ANOTHER object -- an Aura's host (CR 701.3a), a
                  -- creature's attachers (CR 303.4b), the planeswalker or battle an
                  -- attacker was declared against (CR 506.4) -- reaches it through
                  -- this reader, and CR 613 puts no bound on that state. The
                  -- parameter is how `resolve`'s running board gets in, that being
                  -- every caller; the branch below where nothing is movable calls
                  -- affectsGiven with `bounded` itself, which is the same answer
                  -- there because no effect on it can move any other's set.
                  --
                  -- The partial is judged through CR 208.3's gate, which every
                  -- board's accumulator leaves to its readers (see `snapshot`).
                  -- A regression fence, like gatedSeed's and changesMagnitude's:
                  -- every set in the pool that reads power also asks for a
                  -- creature, which a noncreature already fails, so dropping all
                  -- three leaves the suite green (2026-10-05).
                  appliesTo viewOf o ds pc u = case uEffect u of
                    Just k | Just answer <- Map.lookup k ds -> answer
                    _ -> affectsWith grants viewOf (uSource u) o (uAffected u) (noncreaturePT o gs pc) gs
                  -- Fold every part of ONE effect landing in this layer, in the
                  -- order the card lists them (CR 613.6). The ViewOf is the SAME
                  -- for every object the effect reaches, so a count inside it
                  -- cannot see the effect's own work on a sibling.
                  -- CR 613.7 orders effects, not one effect's parts, so CR 205.3d
                  -- is asked against the card types the WHOLE unit gives, computed
                  -- before any part of it is applied (correspondsTo). That is what
                  -- lets a card name the subtype ahead of the card type that
                  -- licenses it, which is how both Song of the Dryads and Life and
                  -- Limb are printed.
                  applyUnit viewOf lenders o pc cs =
                    let parts = NonEmpty.toList cs
                        unitTypes = Foldable.foldl' (\ts c -> cardTypesAfter (gModification c) ts) (PC.cardTypes pc) parts
                        -- A thunk: an effect that lends nothing pays nothing.
                        lenderOf other = Maybe.fromMaybe (textAt gs other) (lenders other)
                     in Foldable.foldl' (\p c -> applyModification lenderOf viewOf (gSource c) (gTimestamp c) gs o unitTypes (gAffected c) (gModification c) p) pc parts
                  -- A gathered effect's parts at this layer, as CR 613.8's ordering
                  -- asks about them. The head part answers for the unit's affected
                  -- set and its timestamp (CR 613.6, CR 613.7a).
                  unitOf cs =
                    let c = NonEmpty.head cs
                     in MkUnit
                          { uEffect = gEffect c,
                            uSource = gSource c,
                            uAffected = gAffected c,
                            uTimestamp = gTimestamp c,
                            uDefining = gDefining c,
                            uCounter = gCounter c,
                            uSetsLand = Foldable.any (setsLandSubtype . gModification) cs,
                            uStrippable = strippable c && gLowest c == Layer.Type,
                            uOrder = gOrder c,
                            uReads = unitReads cs,
                            uWrites = unitWrites cs,
                            uMovable = movableAspects c,
                            uWordSwap = wordSwapOf (gModification c),
                            uTookText = Foldable.any (exchangesText . gModification) cs,
                            uGrantSources = Foldable.fold <$> traverse (grantSources gs) cs,
                            uApply = \viewOf lenders o pc -> applyUnit viewOf lenders o pc cs
                          }
                  -- One object's own P/T-defining ability as a unit (CR 613.4a).
                  -- CR 604.3a(3) makes its affected set the object alone, which is
                  -- why nothing can move it; the pair it writes is the only aspect
                  -- this sublayer writes.
                  --
                  -- uApply reads the CDA back off the partial it is handed rather
                  -- than closing over `cda`, which is how the ONE unit answers for
                  -- whatever `resolve`'s running board holds for that object.
                  definingUnitOf o ts cda =
                    MkUnit
                      { uEffect = Nothing,
                        uSource = o,
                        uAffected = Affected.TheseObjects (Set.singleton o),
                        uTimestamp = ts,
                        uDefining = True,
                        uCounter = False,
                        uSetsLand = False,
                        uStrippable = False,
                        uOrder = Nothing,
                        uReads = definingReads cda,
                        uWrites = Set.singleton PowerA,
                        uMovable = Nothing,
                        uWordSwap = Nothing,
                        uTookText = False,
                        uGrantSources = Just [],
                        uApply = \viewOf _ o2 pc -> applyCharacteristicPT viewOf gs o2 pc
                      }
                  -- CR 613.6's per-object half of movableAspects: an effect whose
                  -- set this object already settled cannot be moved at it.
                  decidedAt ds u = case uEffect u of
                    Just k -> Map.member k ds
                    Nothing -> False
                  -- Apply one effect, recording its decision the first time.
                  -- Re-inserting an existing key rewrites the value just read.
                  applyOne viewOf lenders o (pc, ds) u =
                    let answer = appliesTo viewOf o ds pc u
                        ds2 = case uEffect u of
                          Nothing -> ds
                          Just k -> Map.insert k answer ds
                     in (if answer then uApply u viewOf lenders o pc else pc, ds2)
                  -- Every OTHER battlefield object's state as this layer begins,
                  -- so all of them derive the same order. Lazy, and scanned after
                  -- the projected object. Terminates for projectUpTo's reason: a
                  -- snapshot admits strictly fewer layers.
                  --
                  -- UNGATED, like `seeded`: CR 208.3's noncreature P/T gate is
                  -- applied by each reader (appliesTo, viewOfBoard,
                  -- changesMagnitude), since layer 4 can make a permanent with
                  -- printed numbers a creature partway through this layer. A
                  -- snapshot gated at the layer's start would read the Vehicle
                  -- March animates as powerless, which Parun.ProjectionSpec's "CR
                  -- 613.8a a set reading power depends on animating a Vehicle"
                  -- proves wrong.
                  --
                  -- CR 208.5's substitution, at the same gate `seeded` takes it:
                  -- these partials are what `resolve` applies each effect to, so a
                  -- creature CR 305.7 left with no value for its power needs the 0
                  -- BEFORE applyUnit runs, or addPT's Nothing arm discards CR
                  -- 613.4c's modification and viewOfBoard substitutes the 0 only
                  -- afterwards. Proved by Parun.PowerToughnessSpec's "CR 208.5
                  -- mid-fold under an anthem".
                  snapshot o =
                    let (p, (d, _)) = projectDecidingFrom (const grants) (\_ _ -> id) View.copiableCharacteristics (\l -> admits l && l < lyr) cands o gs
                     in (noValueAt lyr (seedFor o p), d)
                  -- Keyed rather than an association list, because resolve's ViewOf
                  -- looks an object up once per candidate a Count folds over.
                  -- WHNF-strict only, so the snapshots stay lazy.
                  --
                  -- CR 613.8a asks its question over an effect's whole affected
                  -- SET, and CR 613.1 names no zone, so the range is the battlefield
                  -- plus every object this layer's candidates can reach --
                  -- MatchingAnywhere, MatchingOffBattlefield and TheseObjects all
                  -- reach out of it. Narrowed to THIS layer's candidates, and
                  -- narrowed to their affected sets: an object no same-layer effect
                  -- applies to has the same state on the running board as under the
                  -- bound, so scanning it could not change an answer, and paying for
                  -- every library card on every board would.
                  --
                  -- And the sources whose rules text CR 305.7 could take, should one be
                  -- off the battlefield mid-entry (CR 614.12).
                  reachable = Set.unions (GameState.battlefield gs : definingReach : strippedSources : fmap (\c -> candidatesFor (gAffected c) gs) here)
                  strippedSources = if strippingHere then Set.fromList (fmap gSource (filter strippable cands)) else Set.empty
                  strippingHere = lyr == Layer.Type && stripping
                  -- CR 604.3 / 613.4a: where this object's own CDA reads power,
                  -- every object off the battlefield whose CDA defines one --
                  -- Mastercraft Raptor totalling the power of a Tarmogoyf it was
                  -- crafted from, which no other effect at this sublayer reaches.
                  -- Empty on every other projection, which keeps the walk over
                  -- every object off the hot path. Parun.ActivateSpec's Tarmogoyf
                  -- case is the proof.
                  definingReach =
                    if definingMovable
                      then Set.filter (Maybe.isJust . PC.characteristicPT . (\z -> View.copiableCharacteristics z gs)) (Set.difference (Map.keysSet (GameState.objects gs)) (GameState.battlefield gs))
                      else Set.empty
                  otherBoards = Map.fromSet snapshot (Set.delete oid reachable)
                  lostAbility board u = uStrippable u && maybe False (PC.lostRulesText . fst) (Map.lookup (uSource u) board)
                  -- CR 613.8b: an effect that depends on another waits for it, and
                  -- CR 613.7 timestamp order picks the next among those waiting on
                  -- nothing. Re-deriving `ready` each round IS CR 613.8c, and
                  -- removing one effect per pass makes it terminate. An empty
                  -- `ready` means a dependency loop, which CR 613.8b applies in
                  -- timestamp order. `pending` holds EFFECTS, not modifications, and
                  -- `applied` the positions already applied, newest first.
                  --
                  -- CR 305.7 / 613.6: a pending effect whose ability the board has
                  -- lost never starts, and is decided against everywhere, so its
                  -- parts in later layers go with it.
                  resolve applied (pc, ds) others pending = case pending of
                    [] -> ((pc, ds), if lyr == Layer.Type then Just (MkTypeWalk (reverse applied) (Map.insert oid pc (fmap fst others))) else Nothing)
                    _
                      | strippingHere,
                        stopped@(_ : _) <- filter (lostAbility (Map.insert oid (pc, ds) others) . snd) pending ->
                          let gone = Set.fromList (fmap fst stopped)
                              never = Map.fromList (fmap (\k -> (k, False)) (Maybe.mapMaybe (uEffect . snd) stopped))
                              forget (p, d) = (p, Map.union d never)
                           in resolve applied (forget (pc, ds)) (fmap forget others) (filter (flip Set.notMember gone . fst) pending)
                    _ ->
                      let -- One applicability answer per effect per round per
                          -- object, shared by the dependency scan -- this is the
                          -- hot loop. CR 613.6 makes the head part answer for the
                          -- unit.
                          answersAt o p d = fmap (Bifunctor.second (appliesTo view o d p)) pending
                          answerFor ans i = Maybe.fromMaybe False (List.lookup i ans)
                          -- The board as it stands: every battlefield object plus
                          -- the projected one, which need not be there.
                          running = Map.insert oid (pc, ds) others
                          -- What a Count sees: CR 613 puts no bound on the state an
                          -- effect's magnitude is computed from, so a count reads
                          -- the layers below AND this layer's effects that have
                          -- already applied. No recursion, so nothing here has to
                          -- terminate. An object with no entry falls back to the
                          -- bounded view, and noncreaturePT (CR 208.3) and noValueAt
                          -- (CR 208.5) are applied so the two agree. Another OBJECT
                          -- is read off the running board too (CR 701.3a / CR
                          -- 613.1). What still falls back is an id outside every
                          -- same-layer candidate's affected set, which no effect at
                          -- this layer has been applied to -- see reachable above.
                          --
                          -- A peer's OWN peers come off the same board.
                          -- Parun.ProjectionSpec's Synthetic Gilded Trellis case
                          -- proves it: read through fullView, an Equipment's
                          -- host's attachments re-project the Equipment from
                          -- inside its own fold, and the case never finishes.
                          viewOfBoard board o = case Map.lookup o board of
                            Just (p, _) -> Just (View.viewOfCharacteristics (viewOfBoard board) o (noValueAt lyr (noncreaturePT o gs p)) (View.controllerOf o gs) (View.countersOf o gs) gs)
                            Nothing -> bounded o
                          view = viewOfBoard running
                          -- The lenders off the same board, before the effect
                          -- this round applies.
                          lenders o = fmap fst (Map.lookup o running)
                          -- Every object CR 613.8a's question ranges over, the
                          -- projected one first.
                          boards = (oid, pc, ds, answersAt oid pc ds) : fmap (\(o, (p, d)) -> (o, p, d, answersAt o p d)) (Map.toList others)
                          -- CR 613.8a clause (b)'s "what it applies to", asked at one
                          -- object against the board `b` leaves behind EVERYWHERE it
                          -- applies -- changesMagnitude's own posture, and for the
                          -- rule's reason: clause (b) says nothing about the two
                          -- effects sharing an object, so `b` applying to a
                          -- permanent whose characteristics `a`'s filter reads moves
                          -- `a`'s set at a permanent `b` never touched. The
                          -- tentative application is thrown away. `b` is applied
                          -- WHOLE -- half an effect is not a state CR 613 describes.
                          --
                          -- `after` and `afterView` come from the caller so the
                          -- board is built once per PAIR rather than once per
                          -- object; an id outside `after` cannot arise, since
                          -- appliedEverywhere maps over the same `running` that
                          -- `boards` is built from. Reached only when `a`'s filter
                          -- can read a second projection -- changesHere below is the
                          -- other case.
                          changesAt after afterView (i, a) (o, p, d, ans) =
                            not (decidedAt d a)
                              && appliesTo afterView o d (maybe p fst (Map.lookup o after)) a /= answerFor ans i
                          -- The same question where `a`'s affected set reads no
                          -- SECOND projection (affectedReadsPeers): applying `b`
                          -- then moves `a`'s answer only where `b` landed, since
                          -- everywhere else the partial `a` is judged against is the
                          -- one it was already judged against; and `view` answers
                          -- there for the running board, since a filter that reads
                          -- no peer cannot tell the two views apart. So this is
                          -- changesAt with the board-wide application dropped --
                          -- which is what keeps the scan off `reachable`.
                          changesHere b j (i, a) (o, p, d, ans) =
                            not (decidedAt d a)
                              && answerFor ans j
                              && appliesTo view o d (uApply b view lenders o p) a /= answerFor ans i
                          -- `a` depends on `b` when that holds ANYWHERE: CR 613.8a
                          -- asks about the whole affected SET, which is also how CR
                          -- 613.8b's loop becomes visible. Clause (c)'s CDA
                          -- exclusion needs no test -- layer 7a's units are all
                          -- CDAs and no other layer holds one (Unit); clause (b)'s
                          -- "existence" limb is endsAbility's.
                          movesSet x@(_, a) (j, b) =
                            case uMovable a of
                              Nothing -> False
                              Just aspects ->
                                not (Set.disjoint aspects (uWrites b))
                                  && if affectedReadsPeers (uAffected a)
                                    then let after = appliedEverywhere b in Foldable.any (changesAt after (viewOfBoard after) x) boards
                                    else Foldable.any (changesHere b j x) boards
                          -- CR 613.8a clause (b)'s LAST limb: applying `b` changes
                          -- what `a` does to the things it applies to. Only a
                          -- magnitude can move, so what is compared is the P/T `a`
                          -- writes from the SAME base under two views, judged only
                          -- where `a` applies. No decidedAt gate, unlike changesAt:
                          -- a settled set says nothing about magnitude.
                          changesMagnitude (i, a) (_, b) =
                            Set.member PowerA (uWrites a)
                              && let after = appliedEverywhere b
                                     afterView = viewOfBoard after
                                     writtenPT o p = let g = noncreaturePT o gs p in (PC.power g, PC.toughness g)
                                  in Foldable.any
                                       ( \(o, p, _, ans) ->
                                           answerFor ans i
                                             && writtenPT o (uApply a view lenders o p) /= writtenPT o (uApply a afterView lenders o p)
                                       )
                                       boards
                          -- CR 613.8a clause (b)'s last limb again, for an
                          -- effect that reads the TEXT of the things it applies
                          -- to rather than a magnitude: applying `b` can change
                          -- what `a` does to an object by changing the text `a`
                          -- rewrites there.
                          --
                          -- Between two CR 612 word swaps the test is exact: `b`
                          -- changes what `a` does exactly when it rewrites
                          -- something and its word in or out is the one `a`
                          -- replaces. Over-admitting there turns a one-way
                          -- dependency into a loop that CR 613.8b hands back to
                          -- timestamp order, which Parun.ProjectionSpec's "CR
                          -- 613.8b a swap waits for the later one that makes
                          -- its word" proves wrong. Against an exchange it still
                          -- over-admits, not asking whether `a`'s word is among
                          -- what `b` moved; where the word is in neither text
                          -- `a` does nothing either way, so the edge moves no
                          -- result.
                          --
                          -- The compared fields are the TEXT BOX (CR 612.1),
                          -- not the whole record: PC.wordChanges and
                          -- PC.textChangedKeywords are CR 612.3's bookkeeping,
                          -- which a text change writes even when it rewrites
                          -- nothing, so including them would make every text
                          -- change look like a change to every other. The static,
                          -- player and rule-ability lists are text too, and
                          -- Parun.ProjectionSpec's "CR 613.8b a Hack on the Piker
                          -- waits for Kird Ape's text" and its Armored Galleon
                          -- sibling, and the player-effect scenario
                          -- cr-613-8b-an-evolution-on-the-piker-waits-for-the-edgewalker-s-text,
                          -- are boards where only such a list moves. The special
                          -- actions are left out: no text change rewrites one.
                          --
                          -- Asked at layer 3 alone (CR 613.1c), whose effects
                          -- are the only ones to rewrite a text. A layer-6 lend
                          -- adds to what its receiver has and reads only its
                          -- lenders, which is changesGrant's question, so a loss
                          -- reaching only its receiver is independent of it
                          -- (CR 613.7). The scenarios
                          -- agatha-s-soul-cauldron-s-lent-ability-is-lost-with-a-serra-angel-s-printed-ones
                          -- and eater-of-virtue-s-lent-keyword-is-lost-with-a-serra-angel-s-printed-ones
                          -- prove it.
                          --
                          -- Screened on the aspects `b` WRITES, so an effect on
                          -- names alone never reaches the fold.
                          changesText (i, a) (j, b) =
                            let textOf p =
                                  ( PC.keywords p,
                                    PC.subtypes p,
                                    PC.activatedAbilities p,
                                    PC.triggeredAbilities p,
                                    PC.replacementEffects p,
                                    PC.characteristicPT p,
                                    PC.enchant p,
                                    PC.staticAbilities p,
                                    PC.playerAbilities p,
                                    PC.ruleAbilities p
                                  )
                                reachesWord = case (uWordSwap a, uWordSwap b) of
                                  (Just (from, _), Just (bFrom, bTo)) -> from == bFrom || from == bTo
                                  _ -> True
                                -- CR 612.5: an exchange took each text box as
                                -- it began, so only an effect older than it is
                                -- part of what it does. The scenarios
                                -- cr-613-8b-kird-ape-s-hack-and-the-exchange-loop-back-to-timestamp-order
                                -- and
                                -- cr-612-5-a-later-hack-on-one-kird-ape-leaves-the-other-alone
                                -- prove the two sides.
                                couldTake = not (uTookText a) || uTimestamp b < uTimestamp a
                             in lyr == Layer.Text
                                  && couldTake
                                  && not (Set.disjoint (uWrites b) (Set.fromList [Keywords, Subtypes]))
                                  && reachesWord
                                  && Foldable.any
                                    ( \(o, p, _, ans) ->
                                        answerFor ans i
                                          && answerFor ans j
                                          && textOf (uApply b view lenders o p) /= textOf p
                                    )
                                    boards
                          -- `b` applied to every object whose set holds it, judged
                          -- against the board as it stands (CR 613.6).
                          appliedEverywhere = appliedOver running
                          appliedOver board b =
                            let viewOf = viewOfBoard board
                             in Map.mapWithKey (\o (p, d) -> (if appliesTo viewOf o d p b then uApply b viewOf lenders o p else p, d)) board
                          -- CR 613.8a clause (b)'s last limb a third time, for an
                          -- effect that reads the KEYWORDS or ABILITIES of objects
                          -- it does not apply to (CR 702.1c's grant, CR 613.1f's
                          -- lend): applying `b` to one of them changes
                          -- what `a` grants. changesMagnitude's comparison, of the
                          -- abilities `a` writes rather than the P/T, against the
                          -- view and the running board `b` leaves. Screened on the
                          -- aspect first, so the P/T pairs never build the board;
                          -- an effect that reads neither answers the same under
                          -- both and leaves it unforced.
                          --
                          -- Screened next on the lenders `b` applies to, since a
                          -- grant changes only where `b` reaches one its Filter
                          -- admits: a lend of cards in exile never forces the
                          -- board against an effect on the battlefield. The
                          -- screen stands only where that Filter reads nothing
                          -- `b` writes. The scenarios
                          -- cairn-wanderer-finds-nothing-yixlid-jailer-took and
                          -- manascape-refractor-waits-for-joiner-adept-s-grant
                          -- prove the two.
                          changesGrant (i, a) (_, b) =
                            Set.member Keywords (uReads a)
                              && Set.member Keywords (uWrites b)
                              && let touched = lendersTouched a b
                                     after = appliedEverywhere b
                                     afterView = viewOfBoard after
                                     afterLenders o = fmap fst (Map.lookup o after)
                                     granted p = (PC.keywords p, PC.lentKeywords p, PC.activatedAbilities p, PC.triggeredAbilities p)
                                  in maybe True (not . Foldable.null) touched
                                       && Foldable.any
                                         ( \(o, p, _, ans) ->
                                             answerFor ans i
                                               && maybe True (Foldable.any (\(source, lender) -> sourceAdmits source view o lender)) touched
                                               && granted (uApply a view lenders o p) /= granted (uApply a afterView afterLenders o p)
                                         )
                                         boards
                          -- Each lender of `a`'s that `b` applies to, or Nothing
                          -- where that cannot settle what `b` moves.
                          lendersTouched a b =
                            let lands o = maybe False (\(p, d) -> appliesTo view o d p b) (Map.lookup o running)
                                within = candidatesFor (uAffected b) gs
                                touchedOf source
                                  | Set.disjoint (sourceReads source) (uWrites b) = Just (fmap ((,) source) (filter lands (Set.toList (Set.intersection (sourceLenders source) within))))
                                  | otherwise = Nothing
                             in uGrantSources a >>= fmap Foldable.concat . traverse touchedOf
                          -- CR 613.8a clause (b)'s last limb a fourth time, for
                          -- an effect that gives a SUBTYPE: applying `b` can
                          -- change the card types CR 205.3d judges the gain by,
                          -- or the card Duplicant copies its types from.
                          --
                          -- `a` is compared over ONE base, `b` moving only the
                          -- card types and the view, so a subtype `b` itself
                          -- gives or takes is no dependency. The scenario
                          -- cr-613-7-a-newer-darksteel-mutation-replaces-the-knight-an-older-dub-gave
                          -- proves it. PC.lostRulesText is CR 305.7's strip, all
                          -- that shows on a land already of the set type:
                          -- cr-613-8a-a-forest-one-with-the-stars-made-no-land-keeps-its-ability-under-a-jinx-to-forest.
                          changesTypes (i, a) (_, b) =
                            lyr == Layer.Type
                              && let after = appliedEverywhere b
                                     afterView = viewOfBoard after
                                     given p = (PC.subtypes p, PC.lostRulesText p)
                                     retyped o p = p {PC.cardTypes = maybe (PC.cardTypes p) (PC.cardTypes . fst) (Map.lookup o after)}
                                  in Foldable.any
                                       ( \(o, p, _, ans) ->
                                           answerFor ans i
                                             && given (uApply a view lenders o p) /= given (uApply a afterView lenders o (retyped o p))
                                       )
                                       boards
                          -- CR 613.8a relates effects only, and a counter is
                          -- not one (CR 122.1), so it and Snowblind's Y keep CR
                          -- 613.7c's timestamp order:
                          -- data/scenarios/snowblind-applies-before-a-later-minus-one-counter.json
                          -- proves it.
                          waitsOnOne x@(i, a) y@(j, b) =
                            j /= i
                              && not (uCounter a || uCounter b)
                              && ( movesSet x y
                                     || ( not (Set.disjoint (uReads a) (uWrites b))
                                            && (changesText x y || changesMagnitude x y || changesGrant x y || changesTypes x y)
                                        )
                                 )
                          -- CR 613.8a clause (b)'s "existence": applying `b` sets
                          -- the land subtype of `a`'s source, which removes the
                          -- ability generating `a` (CR 305.7). The scenario
                          -- cr-613-8a-spreading-seas-on-an-ashaya-animated-magus-of-the-moon-ends-it
                          -- proves it.
                          --
                          -- Asked of the board as it stands, and of the one `b` will
                          -- meet once the effects it waits for have applied, unless
                          -- `a` is itself one of those
                          -- (docs/decisions/when-a-land-type-setters-reach-is-judged-for-a-dependency.md).
                          endsAbility x@(i, a) y@(j, b) =
                            strippingHere
                              && i /= j
                              && uStrippable a
                              && uSetsLand b
                              && ( strips running a b
                                     || ( not (waitsOnOne y x)
                                            && let earlier = List.sortOn (uTimestamp . snd) (filter ((/= j) . fst) (awaited i [] (awaiting y)))
                                                in not (Foldable.null earlier) && strips (Foldable.foldl' (\board c -> appliedOver board (snd c)) running earlier) a b
                                        )
                                 )
                          strips board a b = case Map.lookup (uSource a) board of
                            Nothing -> False
                            Just (p, d) ->
                              let viewOf = viewOfBoard board
                               in appliesTo viewOf (uSource a) d p b && PC.lostRulesText (uApply b viewOf lenders (uSource a) p)
                          awaiting y = filter (waitsOnOne y) pending
                          -- Everything `queue` waits for, itself included, with
                          -- nothing reached through the effect at `without`.
                          awaited without seen queue = case queue of
                            [] -> seen
                            c : cs
                              | fst c == without || Foldable.elem (fst c) (fmap fst seen) -> awaited without seen cs
                              | otherwise -> awaited without (c : seen) (awaiting c <> cs)
                          dependsOnOne x y = waitsOnOne x y || endsAbility x y
                          -- CR 613.3: the CDAs still pending go first, and CR
                          -- 613.8a(c) lets a dependency join only two of them,
                          -- so the scan below runs over that tier alone.
                          -- data/scenarios'
                          -- conspiracy-makes-a-later-stonework-packbeast-only-the-chosen-type
                          -- proves it.
                          tier = case filter (uDefining . snd) pending of
                            [] -> pending
                            defining -> defining
                          ready = filter (\a -> not (Foldable.any (dependsOnOne a) tier)) tier
                          -- The dependency edges, built only when the whole round
                          -- is blocked.
                          edges = Map.fromList (fmap (\a@(i, _) -> (i, fmap fst (filter (dependsOnOne a) tier))) tier)
                          reach seen queue = case queue of
                            [] -> seen
                            x : xs ->
                              if Set.member x seen
                                then reach seen xs
                                else reach (Set.insert x seen) (Map.findWithDefault [] x edges <> xs)
                          -- On a cycle iff it can reach itself in one step or more.
                          onCycle (i, _) = Set.member i (reach Set.empty (Map.findWithDefault [] i edges))
                          batch = case ready of
                            _ : _ -> ready
                            -- `ready` empty means every remaining effect has an
                            -- outgoing edge, so `cyclic` is never empty and this
                            -- fallback is unreachable; it keeps `minimumBy` total.
                            [] -> case filter onCycle tier of
                              [] -> tier
                              cyclic -> cyclic
                          -- CR 613.7a gives every part of one ability the source
                          -- permanent's timestamp.
                          (chosen, next) =
                            if ordered
                              then Foldable.minimumBy (Ord.comparing (uOrder . snd)) pending
                              else Foldable.minimumBy (Ord.comparing (uTimestamp . snd)) batch
                       in resolve (chosen : applied) (applyOne view lenders oid (pc, ds) next) (Map.mapWithKey (\o st -> applyOne view lenders o st next) others) (filter ((/= chosen) . fst) pending)
                  -- Has landTypesSettled ordered this layer already?
                  ordered = lyr == Layer.Type && Foldable.all (Maybe.isJust . gOrder) here
                  -- Is there anything at this layer CR 613.8 could reorder?
                  movableHere = Set.member lyr movableLayers || definingMovable
                  -- CR 613.8a clause (c) at layer 7a: two P/T-defining abilities
                  -- can depend on each other, and the only aspect that sublayer
                  -- writes is the pair itself. So the general path is needed
                  -- exactly when THIS object's own CDA reads it -- countsItsOwnLayer's
                  -- question, asked of the CDA the fold reached rather than of a
                  -- gathered candidate, since a CDA is neither. Over-admits for
                  -- that function's reason and answers False for almost every
                  -- projection, which is what keeps `resolve` off this sublayer.
                  --
                  -- One object's own reading is the whole test: layer 7a writes
                  -- nothing but P/T, so a CDA that reads neither cannot tell the
                  -- bounded view from the running board, and every OTHER object's
                  -- projection asks this same question of its own CDA.
                  definingMovable = case (lyr, PC.characteristicPT partial) of
                    (Layer.CharacteristicPT, Just cda) -> Set.member PowerA (definingReads cda)
                    _ -> False
                  -- CR 613.4a's units, in a board-wide order so that every object's
                  -- projection breaks a timestamp tie the same way. `oid` is here
                  -- as well as on the battlefield, and so is every other object
                  -- carrying a P/T-defining ability (`definingReach`): CR 604.3
                  -- makes a CDA function in every zone.
                  definingUnits = do
                    (o, (p, _)) <- Map.toAscList (Map.insert oid (seeded, decided) otherBoards)
                    obj <- Maybe.maybeToList (Game.lookupObject o gs)
                    cda <- Maybe.maybeToList (PC.characteristicPT p)
                    pure (definingUnitOf o (Object.timestamp obj) cda)
                  -- Every unit CR 613.8 orders at this layer.
                  pendingHere = fmap unitOf (effectUnits here) <> (if definingMovable then definingUnits else [])
                  -- CR 613.6's memo, populated against `seeded` -- sound only on
                  -- the branch below where nothing is movable.
                  remember ds c = case gEffect c of
                    Nothing -> ds
                    Just k
                      | gLayer c /= lyr || Map.member k ds -> ds
                      | otherwise -> Map.insert k (affectsWith grants bounded (gSource c) oid (gAffected c) gatedSeed gs) ds
               in if movableHere
                    then
                      let ((pc, ds), walk) = resolve [] (seeded, decided) otherBoards (zip [0 :: Int ..] pendingHere)
                       in (pc, (ds, if lyr == Layer.Type then walk else walked))
                    else
                      -- Nothing here can be moved, so no candidate depends on any
                      -- other: CR 613.8 says nothing, CR 613.7 timestamp order
                      -- stands, and judging against `seeded` gives the same answers
                      -- as judging one at a time. Also almost every layer of almost
                      -- every projection, which is why the fold is tighter here --
                      -- the effect's affected set is settled once above rather than
                      -- per candidate.
                      --
                      -- Still grouped into CR 613.6's units, because applyUnit's CR
                      -- 205.3d question is asked of a whole unit and a flat fold
                      -- cannot answer it. Grouping AFTER the sort is sound because
                      -- CR 613.7a gives every part of one ability its source's
                      -- timestamp and List.sortOn is stable, so gatherStatic's
                      -- contiguity survives and effectUnits still finds each unit.
                      --
                      -- No CR 613.3 tier here: staticallyMovable counts every
                      -- CDA's set, so it sends any layer holding one down
                      -- `resolve`.
                      let reached = reaching lyr oid
                          decided2 = Foldable.foldl' remember decided reached
                          applies c = case gEffect c of
                            Nothing -> affectsWith grants bounded (gSource c) oid (gAffected c) gatedSeed gs
                            Just k -> Map.findWithDefault False k decided2
                          inOrder = effectUnits (List.sortOn (\c -> (gOrder c, gTimestamp c)) (filter applies reached))
                       in (Foldable.foldl' (applyUnit bounded (const Nothing) oid) seeded inOrder, (decided2, walked))
            (folded, decisions) = Foldable.foldl' applyLayer (stampBase (Foldable.foldl' applyLayer (View.withAnnouncedX oid gs (seedOf oid gs), (Map.empty, Nothing)) throughSetPT)) fromModify
         in (finish oid gs folded, decisions)
   in forObject

-- CR 208.4b: the accumulator's power and toughness as its base, at CR 208.5's
-- gate for layer 7c, so a creature with no value there has a base of 0.
stampBase :: (PC.ProjectedCharacteristics, a) -> (PC.ProjectedCharacteristics, a)
stampBase (pc, decided) =
  let gated = noValueAt Layer.ModifyPT pc
      -- Forced, as a thunk of either holds the whole record it is read from.
      power = PC.power gated
      toughness = PC.toughness gated
   in seq power (seq toughness (pc {PC.basePower = power, PC.baseToughness = toughness}, decided))

-- CR 208.3: a noncreature permanent has no power or toughness, and only on the
-- battlefield -- a Vehicle in a graveyard keeps its printed numbers. Applied to
-- the FINISHED fold so an uncrewed Consulate Dreadnought reports no power and a
-- crewed one 7 (CR 301.7b), and so a stored +1/+1 on an uncrewed Vehicle starts
-- counting the moment layer 4 makes it a creature (CR 208.3a).
--
-- Applied at the END of projectDeciding: moving it out eta-expands away the
-- candidate-only sharing projectAll rests on, and costs 2x on the aura benchmarks.
noncreaturePT :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
noncreaturePT oid gs pc
  | Set.member CardType.Creature (PC.cardTypes pc) = pc
  | not (Set.member oid (GameState.battlefield gs)) = pc
  | otherwise = pc {PC.power = Nothing, PC.toughness = Nothing, PC.basePower = Nothing, PC.baseToughness = Nothing}

-- CR 208.5: a creature with no value for its power has 0, likewise toughness --
-- reached by a card that strips a characteristic-defining ability (CR 305.7).
-- Guarded on CREATURE, and applied after noncreaturePT: CR 208.3 decides whether
-- this rule's premise is reached at all, so an uncrewed Consulate Dreadnought
-- keeps the Nothing it just got (CR 301.7a).
noValuePT :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
noValuePT pc
  | not (Set.member CardType.Creature (PC.cardTypes pc)) = pc
  | otherwise = case (PC.power pc, PC.toughness pc) of
      -- Nearly every creature: the record kept rather than copied.
      (Just _, Just _) -> pc
      (power, toughness) -> pc {PC.power = Just (Maybe.fromMaybe 0 power), PC.toughness = Just (Maybe.fromMaybe 0 toughness)}

-- noValuePT at a projection bounded to the layers BELOW `bound` -- what a Count
-- reads mid-fold, and what the fold's own accumulator holds as layer `bound`
-- begins. "Has no value" is answerable exactly once CR 613.4a's
-- sublayer has run: below layer 7a every star creature is legitimately without
-- a value and substituting 0 there would report it for all of them, while from
-- 7b on the question is settled and CR 208.5 answers it -- a creature whose CDA
-- CR 305.7 stripped is a 0, not a blank, to anything counting it.
--
-- Layer's derived Ord is CR 613.1's order followed by CR 613.11's Rules, so the
-- comparison is the sublayer test. The precedent is noncreaturePT, CR 208.3's
-- sibling, which the mid-fold readers already apply.
noValueAt :: Layer.Layer -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
noValueAt bound = noValueWhere (< bound)

-- noValueAt for a projection over the layers `admits` names.
noValueWhere :: (Layer.Layer -> Bool) -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
noValueWhere admits = if admits Layer.CharacteristicPT then noValuePT else id

-- Project one object against a PRECOMPUTED candidate list. gather is
-- oid-independent, so a whole-board sweep gathers once and folds each object
-- (projectAll) instead of re-gathering per object. Where CR 208.5 goes for the
-- FINISHED fold; noValueAt above is where it goes for a bounded one.
projectFrom :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectFrom cands =
  -- Bound before the object, so a sweep shares projectWith's candidate-only work.
  let forObject = projectWith (const True) cands
   in \oid gs -> noValuePT (forObject oid gs)

-- projectFrom beside CR 613.6's decisions from the same fold: by gEffect, whether
-- each static ability's effect applied to `oid`, one never asked having no key.
projectFromDeciding :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> (PC.ProjectedCharacteristics, Map.Map (ObjectId.ObjectId, Natural.Type.Natural) Bool)
projectFromDeciding cands oid gs = Bifunctor.first noValuePT (projectDeciding (const True) cands oid gs)

-- CR 613.1: a projection bounded to the layers BEFORE `bound` -- what a Count
-- sees while layer `bound` is being applied.
projectUpTo :: Layer.Layer -> [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectUpTo bound = projectWith (< bound)

-- CR 613.6's answers, as the fold reached them, for every static ability's effect
-- whose lowest layer is at or below `bound`: keyed by gEffect, True when the
-- effect's affected set held `oid` at the layer it started to apply.
--
-- Bounded INCLUSIVELY, unlike projectUpTo: an effect deciding at `bound` decides
-- against its same-layer predecessors (CR 613.7, CR 613.8), so the layer must be
-- run -- which does not spoil the answer, recorded as the effect applied.
decisionsUpTo :: Layer.Layer -> [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> Map.Map (ObjectId.ObjectId, Natural.Type.Natural) Bool
decisionsUpTo bound cands oid gs = snd (projectDeciding (<= bound) cands oid gs)

-- Project every battlefield object against ONE gather: O(gather + P*fold) rather
-- than O(P*(gather+fold)). The hot path for SBA sweeps and combat.
projectAll :: GameState.GameState -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics
projectAll = fst . projectBoard

-- projectAll, and every object off the battlefield, against ONE gather: the two
-- maps one board's legal actions read (#9709). The second's values are thunks
-- until read: an enumeration may ask about any card off the battlefield and
-- usually reads few of them (#6472).
projectBoard :: GameState.GameState -> (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics, Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics)
projectBoard gs =
  let (board, offBoard) = projectEach gs
   in -- A strict map: each value is projected with it.
      (Map.map id board, offBoard)

-- projectBoard with the first map's values thunks too: for a caller reading few
-- of the permanents, or each several times.
projectEach :: GameState.GameState -> (Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics, Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics)
projectEach gs =
  let cands = gather gs
      -- Bound separately, NOT inlined: projectWith does its candidate-only work
      -- when applied to `cands`, so this sharing spans every object on the board.
      forObject = projectFrom cands
   in ( Map.Lazy.fromSet (\oid -> forObject oid gs) (GameState.battlefield gs),
        Map.Lazy.fromSet (\oid -> forObject oid gs) (offBattlefield gs)
      )

-- projectBoard's second map alone.
projectOffBoard :: GameState.GameState -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics
projectOffBoard = snd . projectBoard

-- Every object's id but the battlefield's.
offBattlefield :: GameState.GameState -> Set.Set ObjectId.ObjectId
offBattlefield gs = Set.difference (Map.keysSet (GameState.objects gs)) (GameState.battlefield gs)

-- One object's characteristics out of a projectOffBoard map of the same state, or
-- projected afresh for an id the map does not hold.
projectEachGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectEachGiven pcs oid gs = Map.findWithDefault (project oid gs) oid pcs

-- One object's characteristics out of a PRE-PROJECTED board, falling back to a
-- fresh single-object projection for an id the board does not hold. Every
-- `...Given` reader below is this plus one field read.
--
-- The board is a SNAPSHOT of one GameState, right only while that state is the
-- one being read. The battlefield test keeps the fallback cheap: the board is
-- value-strict, so touching it at all projects every permanent, and an
-- off-battlefield id could never have been a key.
projectGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
projectGiven pcs oid gs =
  let found =
        if Map.null pcs || not (Set.member oid (GameState.battlefield gs))
          then Nothing
          else Map.lookup oid pcs
   in case found of
        Just pc -> pc
        Nothing -> project oid gs

powerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Integer
powerOf = powerGiven Map.empty

powerGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe Integer
powerGiven pcs oid gs = PC.power (projectGiven pcs oid gs)

toughnessOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Integer
toughnessOf oid gs = PC.toughness (project oid gs)

-- | CR 120.6 / 704.5g: what the damage marked on this creature is measured
-- against to be lethal: its toughness, or its power under
-- LethalDamage.MeasuredByPower (Zilortha, Strength Incarnate).
lethalDamageMeasure :: PC.ProjectedCharacteristics -> Maybe Integer
lethalDamageMeasure pc
  | Set.member LethalDamage.MeasuredByPower (PC.lethalDamage pc) = PC.power pc
  | otherwise = PC.toughness pc

-- CR 306.5c: a permanent's loyalty is the number of loyalty counters on it, or
-- its toughness floored at 0 under Modification.LoyaltyIsToughness
-- (docs/decisions/what-a-toughness-that-is-loyalty-does.md). Zero for an
-- object with neither, which CR 704.5i reads as loyalty 0.
loyaltyOf :: PC.ProjectedCharacteristics -> Object.Object -> Natural.Type.Natural
loyaltyOf pc obj
  | PC.loyaltyIsToughness pc = maybe 0 Integer.toNaturalSaturating (PC.toughness pc)
  | otherwise = Map.findWithDefault 0 CounterKind.Loyalty (Object.counters obj)

-- `loyaltyOf` off the board, zero for an object that is not there.
loyaltyOn :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
loyaltyOn oid gs = maybe 0 (loyaltyOf (project oid gs)) (Game.lookupObject oid gs)

-- CR 510.1a: the amount this creature assigns as combat damage. A card can
-- substitute toughness, nothing, or a negative power read as positive (CR
-- 107.1b); power remains the rules default.
combatDamageAmountOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Integer
combatDamageAmountOf oid gs =
  let pc = project oid gs
   in case PC.combatDamageAmount pc of
        Nothing -> PC.power pc
        Just CombatDamageAmount.PowerAsPositive -> fmap abs (PC.power pc)
        Just CombatDamageAmount.EqualToToughness -> PC.toughness pc
        Just CombatDamageAmount.NoCombatDamage -> Just 0

-- CR 510.1b-c: whether this creature assigns all its combat damage as the
-- option says, at its controller's choice or regardless.
hasCombatDamageOption :: CombatDamageOption.CombatDamageOption -> ObjectId.ObjectId -> GameState.GameState -> Bool
hasCombatDamageOption option oid = Maybe.isJust . combatDamageObligation option oid

-- CR 510.1b-c: which of the two, if either.
combatDamageObligation :: CombatDamageOption.CombatDamageOption -> ObjectId.ObjectId -> GameState.GameState -> Maybe CombatDamageObligation.CombatDamageObligation
combatDamageObligation option oid gs = Map.lookup option (PC.combatDamageOptions (project oid gs))

-- CR 702.1c: the objects whose keywords a "the same is true for" grant of
-- `src`'s reads. In a zone, the permanents on the battlefield, and elsewhere
-- the cards (CR 108.2).
-- Through Game.zoneOf, so a card outside the game (CR 400.11), whose
-- Object.zone is a placeholder, is in none: The Holodeck's stand-ins give
-- Cairn Wanderer nothing (data/scenarios/the-holodeck/cr-400-11c-*).
--
-- CR 607.2q / 608.2i: exiled with `src`, the cards that have left exile too
-- (docs/decisions/whether-soulflayer-keeps-the-keywords-of-a-card-that-has-left-exile.md).
keywordHolders :: KeywordHolders.KeywordHolders -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
keywordHolders from src gs = case from of
  KeywordHolders.EverExiledWithSource -> Set.toAscList (Game.everExiled Nothing (Game.acquisitionOf src gs) ExiledPile.OwnAbilities src gs)
  KeywordHolders.InZone Zone.Battlefield -> Set.toAscList (GameState.battlefield gs)
  KeywordHolders.InZone zone -> filter (\oid -> Game.zoneOf oid gs == Just zone && Game.isCardObject oid gs) (Map.keys (GameState.objects gs))

-- Where a static lend of `src`'s walks for its lenders, and the objects there,
-- before its Filter is asked (Modification.GainCardAbilities).
lendersFrom :: LentCards.LentCards -> ObjectId.ObjectId -> GameState.GameState -> (Zone.Zone, [ObjectId.ObjectId])
lendersFrom from src gs = case from of
  LentCards.InExile -> (Zone.Exile, Set.toAscList (GameState.exile gs))
  LentCards.TopOfYourLibrary -> (Zone.Library, foldMap (\you -> Maybe.maybeToList (Game.shownTop you gs)) (View.controllerOf src gs))
  LentCards.InGraveyards -> (Zone.Graveyard, Foldable.concatMap (\pid -> Game.cardsIn Zone.Graveyard pid gs) (GameState.seating gs))
  LentCards.OnTheBattlefield -> (Zone.Battlefield, Set.toAscList (GameState.battlefield gs))
  -- Unprinted: a static lend of bound objects, which names no resolution's
  -- slots; Parun.AbilitySlotLintSpec's "CR 608.2h no card writes a static lend
  -- of bound objects" keeps it out of card data. A resolving one is
  -- Resolve.Common's expandGrant.
  LentCards.Bound -> (Zone.Stack, [])

-- CR 702: an object's keyword abilities after the layer fold, counted per
-- keyword. Most readers want hasKeyword or totalToxic.
keywordsOf :: ObjectId.ObjectId -> GameState.GameState -> Map.Map Keyword.Type.Keyword Natural.Type.Natural
keywordsOf = keywordsGiven Map.empty

keywordsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Map.Map Keyword.Type.Keyword Natural.Type.Natural
keywordsGiven pcs oid gs = PC.keywords (projectGiven pcs oid gs)

-- CR 612.1: what Object.castUsing records for a spell cast for `keyword`: for a
-- Keyword.paidAsPrinted one, the words that ability was printed with. A granted
-- instance (`instanced`, Object.castInstance) has the words it was granted with,
-- a text change reaching no granted ability (CR 612.3). The scenarios
-- cr-612-1-a-blue-endurance-evoked-for-* prove it.
--
-- Unprinted: a card with two evokes a text change words alike would need asking
-- which is paid.
paidWording :: Maybe KeywordInstance.KeywordInstance -> Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Keyword.Type.Keyword
paidWording instanced keyword oid gs
  | Just KeywordInstance.Granted {} <- instanced = keyword
  | Keyword.paidAsPrinted keyword = maybe keyword fst (Map.lookupMin =<< Map.lookup keyword (PC.rewordedKeywords (project oid gs)))
  | otherwise = keyword

-- CR 611.3a / 613.7a: which of `oid`'s instances of `keyword` it has right
-- now, as many as keywordsOf counts: those a grant applying to it is giving,
-- each named by that effect's source and timestamp, and its own for the rest.
-- Own first, then the grants in KeywordInstance order.
--
-- A grant's share is what the fold LOSES without that grant's keyword parts,
-- rather than a count of the grants whose affected set holds `oid`, so CR
-- 613.7's order with a later "loses" effect and CR 613.8's dependencies answer
-- as the fold does: a grant a removal swept away gives nothing.
--
-- The keyword is matched as the grant writes it, which is the keyword as held
-- for every keyword Keyword.grantedBy leaves unchanged.
keywordInstances :: Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> [KeywordInstance.KeywordInstance]
keywordInstances keyword oid gs =
  let cands = gather gs
      held cs = Map.findWithDefault 0 keyword (PC.keywords (projectFrom cs oid gs))
      total = held cands
      grants keyed c = case gModification c of
        Modification.GainKeyword k -> k == keyword && keyed (gSource c, gTimestamp c)
        -- One pricing the keyword otherwise loses the fold no `keyword`.
        Modification.GainKeywordAtManaCost k -> Keyword.familyOf (Keyword.withCost k Nothing) == Keyword.familyOf keyword && keyed (gSource c, gTimestamp c)
        _ -> False
      origins =
        Set.toAscList
          ( Set.fromList
              (fmap (\c -> (gSource c, gTimestamp c)) (filter (grants (const True)) cands))
          )
      shareOf origin = Natural.minusSaturating total (held (filter (not . grants (== origin)) cands))
      granted = do
        (src, ts) <- origins
        n <- [1 .. shareOf (src, ts)]
        pure (KeywordInstance.Granted src ts n)
   in fmap KeywordInstance.Own [1 .. Natural.minusSaturating total (Natural.length granted)] <> granted

-- CR 702.152b: does `oid` have right now the instance Object.castInstance names
-- of the keyword Object.castUsing records? One of its own is counted among the
-- instances worded as printed, `castUsing`'s words; a granted one has the words
-- it was granted with (paidWording). True where no instance was recorded.
hasCastInstance :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasCastInstance oid gs = Maybe.fromMaybe True $ do
  obj <- Game.lookupObject oid gs
  keyword <- Object.castUsing obj
  which <- Object.castInstance obj
  let pc = project oid gs
      isGranted instanced = case instanced of
        KeywordInstance.Own _ -> False
        KeywordInstance.Granted {} -> True
      granted = filter isGranted (keywordInstances keyword oid gs)
      worded = Map.findWithDefault 0 keyword (Keyword.withPrintedPayments (PC.rewordedKeywords pc) (PC.keywords pc))
  pure (if isGranted which then Foldable.elem which granted else worded > Natural.length granted)

-- CR 105.2 / 613.1e: an object's colours after the layer fold. The sole read
-- point -- the closed half never reads Face.manaCost for colour.
colorsOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
colorsOf = colorsGiven Map.empty

colorsGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
colorsGiven pcs oid gs = PC.colors (projectGiven pcs oid gs)

-- CR 602 / 613.1f: an object's activated abilities after the layer system. A
-- Humility'd creature has none.
--
-- CR 702.178a's "as long as your speed is 4" gate is applied HERE, after the
-- layer system, over the finished projection, and re-asked on every read rather
-- than sampled (CR 604.1). viewOfCharacteristics asks the same gate from INSIDE
-- the fold against a layer-bounded board; neither half of this pair is inside
-- it, so it takes the full view.
abilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
abilitiesOf = abilitiesGiven Map.empty

abilitiesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
abilitiesGiven pcs oid gs = View.abilitiesFromCharacteristics (fullView gs) (projectGiven pcs oid gs) oid gs

-- CR 614 / 613 layer 6: an object's replacement effects after the layer system.
-- A Humility'd creature has none -- except the counter- and status-minted rows,
-- which no layer can reach; see shieldOf, finalityOf, stunOf and turnUpOf. The
-- "as long as" clause (CR 611.3a) is asked HERE, against a finished projection,
-- with the source's own controller for CR 109.5's "you".
-- Nothing is latched, so Jared Carthalion's shield goes away the moment the
-- monarchy does, with no trigger and no resolution in between.
--
-- The ZONE is the one the object is in, and CR 113.6b is what it answers: a
-- printed row naming some other zone is not gathered here. The two callers pass
-- the two zones CR 113.6 gives a DEFAULT to -- the battlefield and, for the
-- objects CR 113.6p names, the command zone -- which is why the gate is functionsFromZoneOfRow
-- rather than the bare stated set replacementsAffecting's other walks take. The
-- MINTED rows below take no such gate: each is minted by a rule for the object
-- it is on rather than printed on a face, so none of them can state a zone.
--
-- Nothing OBSERVES that gate yet -- no card in data/cards/ carries a row whose
-- stated set leaves out the zone the object holding it can be in, and dropping it
-- leaves the suite green -- so it is a regression fence resting on CR 113.6b's
-- "only" rather than a proved behaviour. What IS proved is the empty-set limb,
-- by Parun.ZoneReplacementSpec's Rest in Peace pair.
replacementsOf :: Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> [(ReplacementProvenance.ReplacementProvenance, ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)))]
replacementsOf zone oid gs = fmap snd (filter fst (replacementsOfGiven Map.empty zone oid gs))

-- The same rows off a board the CALLER has already projected. replacementsAffecting
-- is why it exists: its walk asks this of every battlefield permanent, and a fresh
-- `project` apiece was one gather per permanent; see #435. projectGiven is the snapshot
-- argument, and the empty map above is its own fallback.
--
-- Each row comes with whether its "as long as" clause holds (CR 611.3a), as a
-- THUNK, rather than filtered on it: Replacement.collect asks a row whether it
-- matches the event first, so a check land's clause, counting the board, is
-- not evaluated for every token entering beside it; see #11528.
replacementsOfGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> [(Bool, (ReplacementProvenance.ReplacementProvenance, ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))))]
replacementsOfGiven pcs zone oid gs =
  let pc = projectGiven pcs oid gs
      -- CR 113.6b first and CR 611.3a second: which zone the row functions
      -- from, then whether its clause holds there (printedRowLives argues the
      -- board that reads against).
      printed pr = (printedRowLives oid gs pr, (ReplacementProvenance.Printed, PrintedReplacement.effect pr))
      minted re = (True, (ReplacementProvenance.Minted, re))
   in -- The one place the two provenances are told apart, which is why the mark
      -- is made HERE rather than inferred downstream: the first segment is the
      -- card's own rules text and every segment after it is a rule minting a row
      -- onto the permanent. See Parun.Types.ReplacementProvenance.
      fmap printed (filter (functionsFromZoneOfRow zone) (PC.replacementEffects pc))
        <> fmap minted (intrinsicReplacementsOf (Game.announcedXOf oid gs) (phyrexianLifePaidOf oid gs) (Game.lookupObject oid gs >>= Object.castUsing) pc)
        <> fmap minted (shieldOf oid gs)
        <> fmap minted (finalityOf oid gs)
        <> fmap minted (stunOf oid gs)
        <> fmap minted (turnUpOf oid gs)

-- The "as long as" clause (CR 611.3a), asked of one printed row against the
-- board the event would happen on.
--
-- CR 614.12: a card-authored condition reads the board an entering permanent
-- would arrive on, which holds neither the permanent itself nor the ones arriving
-- beside it -- boardJudging -- and the view is viewAsEntering's: the
-- permanent's own characteristics are exactly what CR 614.12 asks to be read "as
-- it would exist on the battlefield", and its static abilities reach no other
-- permanent the condition reads.
--
-- Proven by Parun.ReplacementSpec's Frontier Mastodon pairs, one per direction:
-- reanimated beside Jedit Ojanen, and entering at 4/3 under Glorious Anthem.
--
-- Its own function rather than a local of replacementsOf, because CR 611.3a
-- gates a row wherever the row functions: replacementsAffecting's
-- off-battlefield walks ask it of the ability face (abilityFaceOf), where
-- replacementsOf asks it of the projection.
--
-- CR 107.3m: an entry replacement's clause reads the X announced for the spell
-- that became this permanent (Slumbering Trudge's "If X is 2 or less"), proved by
-- data/scenarios/slumbering-trudge-enters-with-three-minus-x-stun-counters-and-tapped-if-x-is-two-or-less.json.
-- CR 400.7d likewise for the objects that spell's costs bound
-- (Binding.paidCostRecord): Scaleguard Sentinels' "if you revealed a Dragon
-- card", proved by its scenarios under data/scenarios.
printedRowLives :: ObjectId.ObjectId -> GameState.GameState -> PrintedReplacement.PrintedReplacement card ability effect -> Bool
printedRowLives oid gs pr =
  let entryX context = case PrintedReplacement.effect pr of
        ReplacementEffect.EntryR _ ->
          context
            { Filter.boundAmounts = Map.singleton Binding.variableX (toInteger (Game.announcedXOf oid gs)),
              Filter.slotObjects = foldMap (Binding.slotObjects . Binding.paidCostRecord . Object.bindings) (Game.lookupObject oid gs)
            }
        _ -> context
   in case PrintedReplacement.condition pr of
        Nothing -> True
        Just cond -> Condition.holds (viewAsEntering fullView gs) (entryX (sourceContext gs (View.controllerOf oid gs) oid)) (boardJudging (PrintedReplacement.effect pr) gs) oid cond

-- CR 113.6b: does this printed replacement row function from `zone`?
-- functionsFromZone's twin for rows, with the same empty-set reading -- a row
-- that states no zone leaves CR 113.6's own defaults standing, and a stated set
-- is the rule's "only", so it replaces them rather than adding to them.
functionsFromZoneOfRow :: Zone.Zone -> PrintedReplacement.PrintedReplacement card ability effect -> Bool
functionsFromZoneOfRow zone pr =
  let zones = PrintedReplacement.functionsFrom pr
   in Set.null zones || Set.member zone zones

-- CR 113.6b's stated set without that default folded in, statesZone's twin: the
-- question a zone CR 113.6 gives no default to has to ask, where "states no zone"
-- must mean "not here" rather than "wherever the caller is looking".
statesZoneOfRow :: Zone.Zone -> PrintedReplacement.PrintedReplacement card ability effect -> Bool
statesZoneOfRow zone = Set.member zone . PrintedReplacement.functionsFrom

-- CR 400.7d's other cost record, Game.announcedXOf's twin: how many of the
-- spell that became this permanent's Phyrexian mana symbols were announced to be
-- paid with life (CR 601.2b). Rule 702.150a's compleated is the one reader.
phyrexianLifePaidOf :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
phyrexianLifePaidOf oid gs = maybe 0 Object.phyrexianLifePaid (Game.lookupObject oid gs)

-- CR 400.7d's third cost record, `phyrexianLifePaidOf` above's twin: which
-- COLORS of mana were spent to cast the spell that became this permanent (CR
-- 702.44b). Rule 702.44a's sunburst is the one reader, and it counts this set.
--
-- Read off the OBJECT for Game.announcedXOf's reason: a payment is not a
-- characteristic, so no CR 613 layer writes it and CR 707.2 does not copy it.
-- Object.manaSpent is the record, carried across the move onto the battlefield
-- by Parun.Engine.Event's arm; CR 106.1b's colorless is not one of CR 106.1a's
-- five colors, so it is not in the set.
--
-- Empty for every object no such spell stands behind, which is CR 702.44b's own
-- "only if the object ... is entering the battlefield from the stack as a
-- resolving spell": nothing else arrives holding a payment.
colorsSpentOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
colorsSpentOf oid gs = case Game.lookupObject oid gs of
  Nothing -> Set.empty
  Just obj -> ManaSymbolText.colorsOf (Object.manaSpent obj)

-- CR 122.1c: the pair of effects one or more shield counters create.
--
-- ONE of each however many counters are on it, per the rule's own "a single
-- replacement effect and a single prevention effect": the count is how many times
-- the pair may still be applied, a batch of damage being one time
-- (Replacement.shieldsApplied), and two counters must not offer CR 616.1's choice
-- two interchangeable candidates.
--
-- Read off Object.counters rather than the projection: counters are not a
-- characteristic (CR 109.3) and the pair is a rule rather than an ability, so
-- the layer system has nothing to remove (CR 122.1c; contrast CR 306.5b, an
-- intrinsic ability). The prevention half's self-scope is likewise read off its
-- SOURCE in Replacement.applies rather than baked into
-- DamagePattern.whichRecipient, which is compared to the
-- event's Recipient TAG (CR 510.1b) and not to which permanent was hit.
shieldOf :: ObjectId.ObjectId -> GameState.GameState -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
shieldOf oid gs =
  if counterCount CounterKind.Shield oid gs == 0
    then []
    else
      [ ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing DestructionRewrite.RemoveShieldCounter),
        ReplacementEffect.DamageR
          ( DamageR.MkDamageR
              DamagePattern.MkDamagePattern
                { DamagePattern.whichKind = Nothing,
                  DamagePattern.whatSource = Filter.Type.And [],
                  -- Rule 122.1c's recipient is the permanent the pair was minted
                  -- onto, which the CR 616.1 loop already scopes by source.
                  DamagePattern.whatRecipient = Nothing,
                  DamagePattern.whoRecipient = Nothing,
                  DamagePattern.whichRecipient = Nothing,
                  -- No player chose this pair's source (CR 609.7a) and nothing
                  -- targeted it (CR 601.2c); rule 122.1c minted it off the
                  -- permanent's counters.
                  DamagePattern.whichSource = Nothing,
                  DamagePattern.boundRecipient = Nothing,
                  DamagePattern.whatAmount = Nothing
                }
              DamageRewrite.PreventRemovingShieldCounter
              -- CR 615.5: the counter removal is part of the REWRITE, so this
              -- minted row carries no riders.
              Seq.empty
              False
              False
          )
      ]

-- How many counters of this kind this object has.
counterCount :: CounterKind.CounterKind Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
counterCount kind oid gs = Map.findWithDefault 0 kind (View.countersOf oid gs)

-- CR 122.1h: the replacement effect one or more finality counters create --
-- "If this permanent would be put into a graveyard from the battlefield, exile
-- it instead."
--
-- ONE row however many counters, per the rule's own "a single replacement
-- effect", which is shieldOf's reading of CR 122.1c one clause over. Where the
-- two rules PART is the spending: rule 122.1c's effects each "remove a shield
-- counter", and rule 122.1h names no removal, so this row is not consumed by
-- being applied and no DestructionRewrite-style rewrite is wanted. A permanent
-- put into a graveyard a second time is exiled a second time.
--
-- Read off Object.counters rather than the projection, for shieldOf's reason:
-- counters are not a characteristic (CR 109.3) and this is a rule rather than an
-- ability, so the layer system has nothing to remove.
--
-- The rule's FROM-ZONE is not in the pattern -- Parun.Types.ZoneChangePattern has
-- no such field -- and does not need to be: replacementsAffecting projects
-- battlefield permanents and the command zone's CR 113.6p objects, and CR 122.1h
-- mints this row from counters on a PERMANENT, which CR 114.5 says an emblem is
-- not and CR 313.2 and CR 315.3 say a vanguard card and a conspiracy are not --
-- so a row minted here can only ever be a candidate while its source is on the
-- battlefield, which is exactly "from the battlefield". The walks that
-- reach the other zones cannot carry it: CR 113.6b gathers PRINTED rows and this
-- one is minted. Filter.IsSource is the rule's "this permanent", the self-scope
-- CR 614.1c's entry rows use.
finalityOf :: ObjectId.ObjectId -> GameState.GameState -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
finalityOf oid gs =
  if finalityCounters oid gs == 0
    then []
    else
      [ ReplacementEffect.ZoneChangeR
          ( ZoneChangeR.MkZoneChangeR
              ZoneChangePattern.MkZoneChangePattern
                { ZoneChangePattern.whenDestination = Just Zone.Graveyard,
                  -- CR 122.1h says nothing about whose graveyard, and CR 400.3
                  -- makes it the owner's whoever controlled the permanent.
                  ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer,
                  ZoneChangePattern.whatObject = Filter.Type.IsSource,
                  ZoneChangePattern.whenDiscarded = Nothing,
                  ZoneChangePattern.causedBy = Nothing,
                  ZoneChangePattern.duringResolution = False
                }
              Zone.Exile
              False
              False
              LibraryPosition.defaultValue
              False
              Nothing
              Seq.empty
          )
      ]

-- CR 122.1h: how many finality counters this object has. Only whether it is zero
-- is ever asked -- the rule's effect is one row at any positive count -- but the
-- count is what the board stores, so counterCount's shape is kept.
finalityCounters :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
finalityCounters oid gs = case Game.lookupObject oid gs of
  Nothing -> 0
  Just obj -> Map.findWithDefault 0 CounterKind.Finality (Object.counters obj)

-- CR 122.1d: the replacement effect one or more stun counters create -- "If a
-- permanent with a stun counter on it would become untapped, instead remove a
-- stun counter from it."
--
-- ONE row however many counters, per the rule's own "a single replacement
-- effect", which is shieldOf's and finalityOf's reading of the same phrase. What
-- makes this SHIELD's shape rather than finality's is the rule's own second
-- sentence: it spells the removal into the effect, so applying the row spends a
-- counter and the count is how many times it may still apply. Rule 122.1h names
-- no removal at all, which is why finalityOf's row survives its own use.
--
-- Read off Object.counters rather than the projection, for shieldOf's reason:
-- counters are not a characteristic (CR 109.3) and this is a rule rather than an
-- ability, so the layer system has nothing to remove.
--
-- No pattern is needed: rule 701.26b's event names one permanent, and
-- Replacement.applies matches this row against its own source alone, which is
-- rule 122.1d's "a permanent with a stun counter on it" -- the counters that
-- create the effect are the ones on the permanent it protects.
stunOf :: ObjectId.ObjectId -> GameState.GameState -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
stunOf oid gs =
  if stunCounters oid gs == 0
    then []
    else [ReplacementEffect.UntapR UntapR.MkUntapR {UntapR.matching = Nothing, UntapR.during = Nothing, UntapR.rewrite = UntapRewrite.RemoveStunCounter}]

-- CR 614.1a / Illusionary Mask: "if the creature that spell becomes ... has not
-- been turned face up and would ... deal damage, be dealt damage ..., instead
-- it's turned face up and ... deals damage, is dealt damage". The damage half of
-- the replacement a face-down status carries (FaceDownState.turnsUpBefore), as
-- rows the CR 616.1 loop orders against every other row on the same event --
-- a prevention shield on the creature among them, which is what makes the order
-- the affected object's controller's.
--
-- Read off Object.facing rather than the projection, stunOf's reason and one
-- more: the replacement is the resolved ability's and not the permanent's (its
-- rulings: it "will continue to apply ... even if Illusionary Mask has left the
-- battlefield"), so no layer can take it away. Turning face up ends the status,
-- which is what ends the rows.
--
-- The other two events are turned up at their own funnels, where no other
-- replacement effect reaches the event: CR 510.1's assignment
-- (Parun.Engine.Damage.gatherCombatDamage) and CR 701.26a's tap
-- (Parun.Engine.Event.Core.tap).
turnUpOf :: ObjectId.ObjectId -> GameState.GameState -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
turnUpOf oid gs =
  let anyDamage =
        DamagePattern.MkDamagePattern
          { DamagePattern.whichKind = Nothing,
            DamagePattern.whatSource = Filter.Type.And [],
            DamagePattern.whatRecipient = Nothing,
            DamagePattern.whoRecipient = Nothing,
            DamagePattern.whichRecipient = Nothing,
            DamagePattern.whichSource = Nothing,
            DamagePattern.boundRecipient = Nothing,
            DamagePattern.whatAmount = Nothing
          }
      damageRow matching = [ReplacementEffect.DamageR DamageR.MkDamageR {DamageR.matching = matching, DamageR.rewrite = DamageRewrite.TurnFaceUp, DamageR.riders = Seq.empty, DamageR.optional = False, DamageR.eachSource = False}]
      row event = case event of
        -- The candidate IS the row's source: the damage's source in the first,
        -- its recipient in the second.
        TurnUpEvent.DealsDamage -> damageRow anyDamage {DamagePattern.whatSource = Filter.Type.IsSource}
        TurnUpEvent.IsDealtDamage -> damageRow anyDamage {DamagePattern.whatRecipient = Just Filter.Type.IsSource}
        TurnUpEvent.AssignsCombatDamage -> []
        TurnUpEvent.BecomesTapped -> []
   in case fmap Object.facing (Game.lookupObject oid gs) of
        Just (Facing.FaceDown state) -> Foldable.concatMap row (Set.toList (FaceDownState.turnsUpBefore state))
        _ -> []

-- CR 122.1d: how many stun counters this object has. counterCount's shape, and
-- for its reason -- the count is what the board stores, and only whether it is
-- positive decides that the row exists.
stunCounters :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
stunCounters oid gs = case Game.lookupObject oid gs of
  Nothing -> 0
  Just obj -> Map.findWithDefault 0 CounterKind.Stun (Object.counters obj)

-- CR 306.5b / 614.1c: a planeswalker's intrinsic "enters with loyalty counters"
-- replacement, CR 310.4b's twin for a battle's defense, and rule 702.136a's riot
-- and CR 715.3a's Saga lore counter beside them. The keyword call at the end
-- also mints CR 702.37b's megamorph row, a CR 614.1e one.
--
-- CR 310.9a's protector is NOT here, though it too is chosen as a battle enters:
-- rule 310.9a names no ability and cites no rule 614. See
-- Parun.Engine.Event.Entry.designateProtector.
--
-- Minted from the finished projection rather than stored on the card, so it is
-- keyed on the PROJECTED card type and reads the PROJECTED loyalty, a copiable
-- value under CR 707.2 (CR 707.5). Minting AFTER the layer fold puts the intrinsic
-- rows -- CR 306.5b's, CR 310.4b's and CR 715.3's -- outside the lists a CR
-- 613.1f wipe empties, so each reads PC.lostAbilities instead (the non-mana
-- kind; Parun.Engine.Subtype.intrinsicManaOf reads the mana one); riot, being
-- a keyword, is inside the fold. The scenario
-- gideon-blackblade/cr-613-1f-cast-under-humility-on-his-turn-enters-with-no-loyalty
-- proves it.
-- `announcedX` is CR 107.3m's, and the loyalty arm is this
-- function's reader of it: a printed loyalty of X is settled at CR 601.2b before
-- it arrives. The rule's other reader is a CR 614.1c row a card writes, which
-- Parun.Engine.Event's entry loop substitutes into (Protean Hydra).
--
-- CR 702.150a's compleated is a ROW OF ITS OWN below rather than arithmetic
-- inside the loyalty arm, so CR 616.1e can order it against CR 614.16's counter
-- multipliers -- Tamiyo, Compleated Sage under a Doubling Season is the board
-- where the two orders disagree. Read off the same finished projection, so a
-- compleated ability the CR 613 fold removed is gone.
intrinsicReplacementsOf :: Natural.Type.Natural -> Natural.Type.Natural -> Maybe Keyword.Type.Keyword -> PC.ProjectedCharacteristics -> [ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
intrinsicReplacementsOf announcedX phyrexianLifePaid castUsing pc =
  ( -- CR 614.1c: the entering object is the ability's own source, so the pattern
    -- is Filter.IsSource.
    if Set.member CardType.Planeswalker (PC.cardTypes pc) && not (Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc))
      then
        fmap
          ( \printed ->
              let n = case printed of
                    Loyalty.Literal m -> m
                    Loyalty.Variable -> announcedX
               in ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.WithCounters (WithCounters.one CounterKind.Loyalty (Quantity.Type.Literal (toInteger n)))))
          )
          (Maybe.maybeToList (PC.loyalty pc))
      else []
  )
    -- CR 702.150a's compleated, minted as its own CR 614.1c row so CR 616.1e
    -- orders it against every other row modifying the same entry. Minted only
    -- when life was actually paid, because rule 702.150a's own condition is
    -- "chose to pay life": a row that subtracted nothing would still cost the
    -- controller an ordering prompt.
    <> ( if Set.member CardType.Planeswalker (PC.cardTypes pc)
           && Map.member Keyword.Type.Compleated (PC.keywords pc)
           && phyrexianLifePaid > 0
           then [ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.Compleated phyrexianLifePaid))]
           else []
       )
    -- CR 310.4b's intrinsic defense counters -- CR 306.5b's clause one rule
    -- number over, keyed on the projected card type and lost the same way.
    -- data/scenarios/battle's
    -- cr-310-4b-a-battle-titania-s-song-strips-as-it-enters-gets-no-defense-counters
    -- proves it.
    <> ( if Set.member CardType.Battle (PC.cardTypes pc) && not (Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc))
           then
             fmap
               (\(Defense.MkDefense n) -> ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.WithCounters (WithCounters.one CounterKind.Defense (Quantity.Type.Literal (toInteger n))))))
               (Maybe.maybeToList (PC.defense pc))
           else []
       )
    -- No CR 612.1 rewrite, as for every mint (mintedTriggeredAbilitiesOf): a
    -- keyword PAYLOAD (protection's quality, devour's) was already rewritten at
    -- layer 3 through WordSwap.rewriteKeyword.
    <> Keyword.mintedReplacementsOf (PC.keywords pc)
    <> Keyword.castForReplacementsOf castUsing (PC.keywords pc)
    -- CR 715.3a's intrinsic lore counter -- or CR 715.3b's chosen number, which
    -- rule 715.3b substitutes for it on a Saga with read ahead -- minted off the
    -- same projection as CR 306.5b's, and lost the same way.
    <> Saga.entryReplacementsOf pc

-- CR 614.4: replacementsAffecting for an entry, with the rows of what the
-- event's own entries took off the battlefield, and those it gave others (riot
-- from Rhythm of the Wild). A row still there without them keeps its live CR
-- 611.3a clause, so a condition reads the board as each entry applies:
-- Blackcleave Cliffs once Dryad Arbor is devoured.
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md.
-- Proved by the cr-614-12-rescuer-sphinx-* and cr-614-4-* scenarios in
-- data/scenarios/entry-replacement.
replacementsEntering :: GameState.GameState -> [AffectingRow]
replacementsEntering gs =
  let live = replacementsAffecting (Game.eventBoard gs)
      standing = Map.fromListWith (flip (<>)) (fmap (\(lives, row) -> (row, [lives])) live)
      rejudged now (lives, row) = case Map.lookup row now of
        Just (judged : later) -> (Map.insert row later now, (judged, row))
        _ -> (now, (lives, row))
   in maybe live (snd . Traversable.mapAccumL rejudged standing . replacementsAffecting) (Game.withEntryDeparted gs)

-- One row replacementsAffecting answers: whether its CR 611.3a clause holds,
-- and its source, provenance and effect.
type AffectingRow = (Bool, (ObjectId.ObjectId, ReplacementProvenance.ReplacementProvenance, ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))))

-- CR 614.1: every replacement effect active on the battlefield -- plus the
-- emblems and vanguard cards CR 113.6p keeps working in the command zone, see the walk -- PAIRED
-- WITH ITS SOURCE, since a ControllerRelation pattern (CR 109.5's "you") is
-- unanswerable without it. Short-circuits when nothing in either place has one.
-- A permanent whose only rows are on its own entry may be left out once it has
-- entered (`offers`).
--
-- The short-circuit reads COPIABLE values while the result reads the PROJECTION,
-- sound only because every route to an unprinted replacement effect is covered:
-- `EntryR AsCopy` on a card that is itself a base card with one, CR 122.1c's
-- shield counters, CR 122.1h's finality counters, a minting keyword printed on,
-- copied by, or granted by a face, one of the three TYPES the rules mint an entry
-- replacement from printed on or copied by a face (copiableMintsType), a
-- static ability writing one of those three (grantsMintingType), a static
-- ability granting a quoted replacement ability outright (grantsReplacement),
-- or an exchange of text boxes (CR 612.5, grantsKeywordWhere's
-- ExchangeTextBoxes arm).
-- The disjuncts that read a face are copy-aware -- through copiableReplacementsOf,
-- copiableMintsType, anyCopiableKeyword and staticAbilitiesOf -- so a copy
-- answers off the text it copied rather than the copier's (CR 707.2), which is
-- what the data/scenarios/copy scenarios on an Unstable Shapeshifter's copy prove a disjunct at a time.
--
-- CR 731.2a's MERGE is inside that same copy-awareness and needs no route of its
-- own: Parun.Engine.Event.Merge.merge stamps the merged copiable record where a copy
-- effect stamps its snapshot (CR 613.2a puts the two in one sublayer), so all
-- four readers see an under component's replacement effect. data/scenarios/mutate/cr-702-140e-a-replacement-effect-under-the-topmost-component-still-applies.json
-- is what proves it; before #3371 the merge WAS an
-- uncovered route, and this enumeration was false.
--
-- The three grantor limbs (grantorHas) are asked of the BATTLEFIELD, which is
-- not where every grant comes from, so the gate mirrors the REST of
-- gatherGiven's arms beside them: storedWrites is its `stored` arm (CR
-- 611.2a) and elsewhereGrants its emblem, stack, graveyard, hand and library
-- arms (CR 114.4, CR 113.6).
-- Parun.ProjectionSpec's three "still prevents the damage" boards are one each.
-- A third disjunct sits beside them for a question that is not about a grant at
-- all -- an emblem carrying its OWN printed row -- and the walk widens with it;
-- both are argued where they are written.
--
-- gatherGiven's remaining three arms need no disjunct, and each for a reason
-- rather than by omission. `designations` emits only menace (CR 701.60c) and
-- `bestows` only rule 702.103b's type line and enchant, none of which either
-- mint predicate is True of. `counters` emits CR 122.1b's keyword counters,
-- whose enumeration -- flying, first strike, double strike, deathtouch, decayed,
-- exalted, haste, hexproof, indestructible, lifelink, menace, reach, shadow,
-- trample, vigilance and their variants -- does not meet
-- Keyword.mintsReplacement's set anywhere, so no keyword counter can put a
-- replacement effect on a permanent. (CombatRestriction's copy of this gate does
-- NOT get that argument: decayed is on both lists.)
--
-- No face is looked up here any more: each of those four readers falls back to
-- the printed face on its own, and an object that has none answers False from
-- inside them rather than from a guard around the lot.
replacementsAffecting :: GameState.GameState -> [AffectingRow]
replacementsAffecting gs =
  let onBattlefield = Set.toList (GameState.battlefield gs)
      -- CR 122.1c's pair, CR 122.1h's row and CR 122.1d's row are minted from
      -- COUNTERS, so none of them is on any base face -- which is why all three
      -- are asked before any copiable value is.
      baseHas oid =
        counterCount CounterKind.Shield oid gs > 0
          || finalityCounters oid gs > 0
          || stunCounters oid gs > 0
          -- Illusionary Mask's rows are minted from the face-down STATUS
          -- (turnUpOf), which no base face lists either.
          || not (Foldable.null (turnUpOf oid gs))
          || Foldable.any (offers oid . PrintedReplacement.effect) (copiableReplacementsOf oid gs)
          -- The TYPE disjunct keeps CR 306.5b's, CR 310.4b's and CR 715.3a's
          -- intrinsic replacements inside the short-circuit: none of the three
          -- appears in any base face's list.
          || copiableMintsType oid gs
          || anyCopiableKeyword Keyword.mintsReplacement oid gs
      -- CR 614.12: a row on how its own source alone enters (a check land's)
      -- applies to no event but that entry (Replacement.applies), so a permanent
      -- printing no other has nothing to offer once it has entered, and a
      -- projection of it is not forced; see #15416.
      offers oid effect = case effect of
        ReplacementEffect.EntryR (EntryR.MkEntryR matching _) -> Map.member oid (Scratch.enteringSubjects (GameState.scratch gs)) || not (Filter.confinedToSource matching)
        _ -> True
      -- A static ability granting what `mints` names: a keyword minting a
      -- replacement, a type minting one -- the route in for a permanent that is
      -- a Saga, a planeswalker or a battle only at layer 4 (CR 613.1d), which
      -- the copiable type disjunct above cannot see -- or a QUOTED replacement
      -- ability (CR 613.1f; Parun.CommanderSpec's Master Chef case proves it).
      -- Asked of the GRANTOR rather than the grantee: a static ability's
      -- affected set is not known without the projection this gate exists to
      -- skip, so a board holding a grantor is walked whole.
      grantorHas oid = Foldable.any (Foldable.any mints . StaticAbility.modifications) (View.staticAbilitiesOf oid gs)
      -- With no grantor anywhere, a permanent's rows are its own -- those of its
      -- copiable text, less what an effect removed -- so only the
      -- permanents `baseHas` admits are walked, against ONE gather; with one,
      -- every permanent is, against ONE whole-board projection rather than a
      -- gather per permanent (#435). A board of token copies beside a check land
      -- projected every copy for the land's row alone; see #11541. Both are
      -- THUNKS, which the short-circuit below decides whether to force. Same
      -- answers, for the reason at projectGiven -- this and replacementsOfGiven
      -- are pure functions of the same GameState.
      granted = Foldable.any grantorHas onBattlefield || elsewhereHas
      walked = if granted then onBattlefield else filter baseHas onBattlefield
      pcs =
        if granted
          then projectAll gs
          else let cands = gather gs in Map.fromList (fmap (\oid -> (oid, projectFrom cands oid gs)) walked)
      forOne zone oid = fmap (\(live, (provenance, re)) -> (live, (oid, provenance, re))) (replacementsOfGiven pcs zone oid gs)
      -- The grantors standing where `grantorHas` cannot see them, asked its
      -- three limbs (`mints`) again: a stored effect and an
      -- off-battlefield static ability write the same modifications a
      -- permanent's static ability does. Parun.ZoneReplacementSpec's Can't Stay
      -- Away case proves the grantsReplacement limb. A sticker's grant
      -- (stickerWrites, CR 123.7) is the third.
      mints m = grantsKeywordWhere Keyword.mintsReplacement m || grantsMintingType m || grantsReplacement m
      elsewhereHas = storedWrites mints gs || elsewhereGrants mints gs || stickerWrites mints gs
      -- CR 604.2's second limb: a static ability's replacement effect stays
      -- active while the object with the ability remains "in the appropriate
      -- zone, as described in rule 113.6", and CR 113.6p is the arm of that list
      -- which names emblems and vanguard cards -- CR 114.4 and CR 902.7 again,
      -- from each object's own rule. So an
      -- emblem's own printed rows are gathered here, where the two grantor
      -- disjuncts above find nothing: an emblem that grants nobody anything
      -- writes no Modification for either of them to read, and CR 114.5 keeps it
      -- off the battlefield `baseHas` walks.
      --
      -- CR 902.7 puts a face-up VANGUARD card's printed rows here on the same
      -- terms, which is why the test is Vanguard.functionsFromCommandZone -- rule
      -- 113.6p's own list -- and not Source.OfEmblem. It is a narrowing all the
      -- same, and the same one Parun.Engine.CombatRestriction.inForce and
      -- Parun.Engine.Event's `inCommand` make: the command zone also holds a
      -- commander and a dungeon card, whose printed abilities CR 113.6's default
      -- leaves functioning on the battlefield. Reading rule 113.6p's list is
      -- reading the rulebook, not an effect's identity.
      -- data/scenarios/vanguard/cr-902-7-a-vanguard-s-replacement-effect-doubles-its-owner-s-creature-damage.json
      -- proves the admitting half, and Parun.CommanderSpec's Anafenza board
      -- the excluding one: her row states no zone, so a commander in the zone
      -- replaces nothing.
      --
      -- The gate disjunct is deliberately NOT folded into elsewhereGrants beside
      -- it: that function asks what a Modification WRITES, and it is shared
      -- verbatim with CombatRestriction.inForce's `anyMinted`, which does not ask
      -- this question at all. Copiability is not asked either, unlike `baseHas`:
      -- CR 114.3 makes the emblem's abilities the whole of it, CR 313.2 and CR
      -- 315.3 keep a vanguard card and a conspiracy in this zone all game, and no
      -- copy effect reaches any of them.
      --
      -- CR 113.6b is the OTHER limb this zone meets, and it sits BESIDE rule
      -- 113.6p in that list rather than under it: a commander's or a dungeon
      -- card's printed row that NAMES this zone functions from it too, its own
      -- rule deciding only where the row states no zone. So the zone's objects
      -- are SPLIT rather than filtered -- rule 113.6p's take the projecting walk
      -- below, whose functionsFromZoneOfRow keeps their unstated rows, and
      -- everything else in the zone reaches `stated` through statesZoneOfRow
      -- alone. gatherGiven's fromCommandZone makes the same split with the same
      -- two tests. Parun.CommanderSpec's "CR 113.6b a commander's replacement row
      -- that states the command zone functions from there" proves both halves,
      -- one board apiece.
      (inCommand, statingCommand) = List.partition (\oid -> Vanguard.functionsFromCommandZone oid gs) (Set.toList (GameState.command gs))
      commandZoneHas oid = case View.abilityFaceOfId oid gs of
        Nothing -> False
        Just face -> not (Foldable.null (Face.replacementEffects face))
      -- A printed row of an object off the battlefield. CR 604.2: it lives only
      -- while the object has the ability, so not once an effect took it (CR
      -- 613.1f), a removal of its name included. Asked in the liveness thunk,
      -- which costs a gather only for a row that matches the event. The
      -- scenarios zone-replacement/cr-613-1f-yixlid-jailer-leaves-dearly-departed-no-counter-to-give
      -- and patriars-humiliation/cr-604-2-a-humiliated-darksteel-colossus-* prove
      -- it in a graveyard, a hand and on the stack.
      rowElsewhere oid pr = (not (removed (PrintedReplacement.name pr) oid) && printedRowLives oid gs pr, (oid, ReplacementProvenance.Printed, PrintedReplacement.effect pr))
      removed = namedAbilityRemoval gs
      -- CR 113.6b's stated set, in the zones CR 113.6 gives no default that
      -- reaches a replacement row: Nexus of Fate's "would be put into a graveyard
      -- from anywhere" names every one of them, and a row that states nothing is
      -- left to the two walks above. So this arm asks statesZoneOfRow rather than
      -- functionsFromZoneOfRow, gatherGiven's hidden-zone arms' reading for
      -- gatherGiven's reason: an unstated row gathered here would have every card
      -- in every library replacing events from inside it. The command zone is one
      -- of them for everything rule 113.6p does not name, which is the split
      -- above.
      --
      -- The ability face (abilityFaceOf), which is how every off-battlefield arm
      -- of gatherGiven reads one, rather than the projection the two walks above
      -- take: `project` is what the short-circuit beneath exists to skip. A
      -- removal and the "as long as" clause (CR 611.3a) still gate each row
      -- (rowElsewhere).
      --
      -- MINTED rows are deliberately absent from THIS arm: CR 122.1c, 122.1d and
      -- 122.1h mint theirs from counters on a PERMANENT, and every other
      -- minted row a projection carries is CR 614.1c's entry rewrite, which a
      -- card that is not entering cannot use. Two rules mint a row into a zone
      -- this arm reads -- CR 702.35a into a hand and CR 702.52a into a graveyard
      -- -- and `mintedInHand` and `mintedInGraveyard` below are their own arms.
      --
      -- CR 406.3a: a card exiled face down has no characteristics, so it carries
      -- no row to state anything. Object.exiledFaceDown is CR 406.3's status,
      -- and False on every card in the four other zones this walk reaches --
      -- gatherGiven's fromStatingCard takes the same guard for the same rule.
      statedFrom zone stating oid = case Game.lookupObject oid gs of
        Nothing -> []
        Just obj | Object.exiledFaceDown obj -> []
        Just obj | not (mayStateZone stating obj) -> []
        Just obj -> case View.abilityFaceOf oid obj gs of
          Nothing -> []
          Just face ->
            fmap
              (rowElsewhere oid)
              (filter (statesZoneOfRow zone) (Face.replacementEffects face))
      -- The stack has a default where the four zones above have none, so it gets
      -- its own arm: CR 113.6's first sentence functions an instant's or a
      -- sorcery's abilities while the object is on the stack, and CR 113.6b's
      -- stated set overrides that in both directions. gatherGiven's fromSpell is
      -- the same pair on a static ability, down to reading the card TYPES off the
      -- ability face -- a classification rather than an identity -- and this arm
      -- takes no mayStateZone prefilter for the same reason it takes the
      -- default: an unstated row belongs here, and the stack is short.
      fromSpellRow oid = case Game.lookupObject oid gs of
        Nothing -> []
        Just obj -> case View.abilityFaceOf oid obj gs of
          Nothing -> []
          Just face ->
            let isSpellStatic = not (Set.null (Set.intersection spellStaticTypes (TypeLine.types (Face.typeLine face))))
                keeps pr =
                  if Set.null (PrintedReplacement.functionsFrom pr)
                    then isSpellStatic
                    else statesZoneOfRow Zone.Stack pr
             in fmap
                  (rowElsewhere oid)
                  (filter keeps (Face.replacementEffects face))
      -- CR 702.35a's replacement, minted for a card in a HAND rather than read
      -- off its printed list -- `statedFrom`'s sibling, and one of the two
      -- places a rule mints a row into a zone the two projecting walks above do
      -- not reach (`mintedInGraveyard` below is the other).
      -- Parun.Engine.Keyword.handReplacementsOf is what decides which keywords
      -- reach it, and madness is the only one.
      --
      -- Minted off the PROJECTION's keywords (CR 613.1 names no zone), projected
      -- only for a card printing madness or while a grantor writes it
      -- (`handMintingKeywordsGiven`), which keeps the walk from projecting every
      -- card in every hand. Parun.CastSpec's "CR 702.35a Falkenrath Gorger gives
      -- a Vampire card in hand madness" proves the granted direction.
      --
      -- ReplacementProvenance.Minted, replacementsOfGiven's mark for every row a
      -- rule writes onto an object rather than a face printing it.
      mintedInHand oid = fmap (\re -> (True, (oid, ReplacementProvenance.Minted, re))) (Keyword.handReplacementsOf (handMintingKeywordsGiven keywordsHere handGrantInForce oid gs))
      -- A thunk, so the grantor walk runs once per gather rather than per card.
      handGrantInForce = madnessGrantInForce gs
      -- One gather for every card in a hand or a graveyard the two walks
      -- project, and none where they project none.
      keywordsHere = let forObject = projectFrom (gather gs) in \oid -> PC.keywords (forObject oid gs)
      -- CR 702.52a's replacement, minted for a card in a GRAVEYARD --
      -- `mintedInHand`'s sibling one zone over.
      -- Parun.Engine.Keyword.graveyardReplacementsOf is what decides which
      -- keywords reach it, and dredge is the only one.
      --
      -- Minted off the PROJECTION's keywords (CR 613.1 names no zone): Yixlid
      -- Jailer's "cards in graveyards lose all abilities" takes the dredge away,
      -- and The Necrobloom's "land cards in your graveyard have dredge 2" gives
      -- one. data/scenarios/zone-replacement's Yixlid Jailer and The
      -- Necrobloom scenarios prove the two directions.
      --
      -- Gated so the walk does not project every card in every graveyard: a
      -- card is projected only when mintsOffBattlefield lets it: its ability face
      -- has such a keyword, or some grantor writes one (`graveyardGrantInForce`).
      --
      -- No mayStateZone prefilter beside it, `mintedInHand`'s posture: a
      -- MINTED row is not printed in a face's list, so there is no
      -- functions-from set on it to consult -- rule 702.52a states the zone
      -- itself, and this walk is the zone.
      mintedInGraveyard oid = case View.abilityFaceOfId oid gs of
        Nothing -> []
        Just face
          | not (mintsOffBattlefield Keyword.graveyardReplacementsOf graveyardGrantInForce face) -> []
          | otherwise -> fmap (\re -> (True, (oid, ReplacementProvenance.Minted, re))) (Keyword.graveyardReplacementsOf (Map.keysSet (keywordsHere oid)))
      -- Does anything grant a keyword that mints a graveyard row? A thunk: only
      -- a graveyard card whose ability face has no such keyword forces it.
      graveyardGrantInForce = mintingGrantInForce Keyword.graveyardReplacementsOf gs
      stated =
        Foldable.concatMap fromSpellRow (Game.allStacks gs)
          <> Foldable.concatMap (statedFrom Zone.Graveyard (rowStating Zone.Graveyard)) (graveyardCards gs)
          <> Foldable.concatMap mintedInGraveyard (graveyardCards gs)
          <> foldStatingCards stateable GameState.hand (rowStating Zone.Hand) (statedFrom Zone.Hand) gs
          <> foldZoneCards GameState.hand mintedInHand gs
          <> foldStatingCards stateable GameState.library (rowStating Zone.Library) (statedFrom Zone.Library) gs
          <> Foldable.concatMap (statedFrom Zone.Exile (rowStating Zone.Exile)) (Set.toList (GameState.exile gs))
          <> Foldable.concatMap (statedFrom Zone.Command (rowStating Zone.Command)) statingCommand
      rowStating = statingPrintings KnownPrintings.replacementsStating gs
      stateable = stateableIn gs
      -- The short-circuit guards the two walks that PROJECT, and nothing else:
      -- `stated` reads ability faces, behind mayStateZone everywhere but the
      -- stack, so it costs what gatherGiven's stating walks cost and answers []
      -- on a board with no such row without any of the reads baseHas makes.
      onBoard =
        if not (granted || not (Foldable.null walked) || Foldable.any commandZoneHas inCommand)
          then []
          else Foldable.concatMap (forOne Zone.Battlefield) walked <> Foldable.concatMap (forOne Zone.Command) inCommand
   in onBoard <> stated

-- The keywords of a card in a hand that CR 702.35a's discard replacement is
-- minted from (Keyword.handReplacementsOf) -- the projection's, since CR 613.1
-- names no zone, so an effect granting or removing madness there is seen.
--
-- Projected when the ability face (abilityFaceOf) has madness, so an effect
-- removing it is seen, or when some grantor writes madness
-- (`keywordGrantInForce`), so one granting it is. A card whose ability face has
-- none on a board granting none skips the projection and answers empty, the
-- projection's set differing there only in keywords that mint nothing in a
-- hand.
handMintingKeywordsOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
handMintingKeywordsOf oid gs = handMintingKeywordsGiven (\x -> keywordsOf x gs) (madnessGrantInForce gs) oid gs

-- `handMintingKeywordsOf` with `madnessGrantInForce`'s answer and a card's
-- projected keywords handed in, for a walk over every hand that takes both once.
handMintingKeywordsGiven :: (ObjectId.ObjectId -> Map.Map Keyword.Type.Keyword Natural.Type.Natural) -> Bool -> ObjectId.ObjectId -> GameState.GameState -> Set.Set Keyword.Type.Keyword
handMintingKeywordsGiven projected granted oid gs = case View.abilityFaceOfId oid gs of
  Nothing -> Set.empty
  Just face
    | not (mintsOffBattlefield Keyword.handReplacementsOf granted face) -> Set.empty
    | otherwise -> Map.keysSet (projected oid)

-- Does anything grant madness (`keywordGrantInForce`)?
madnessGrantInForce :: GameState.GameState -> Bool
madnessGrantInForce = mintingGrantInForce Keyword.handReplacementsOf

-- CR 113.6 / 613.1: the gate every off-battlefield read of KEYWORD-MINTED
-- abilities takes before it projects a card -- does the card's ability face
-- (abilityFaceOf) hold a keyword the roster `mints` answers for, or is a grant
-- of one in force (`granted`, mintingGrantInForce's answer)? A card failing both
-- has no such keyword in its projection either, so the projection is skipped.
-- Madness in a hand, dredge in a graveyard, and Parun.Engine.Event.Trigger's
-- recover, haunt and suspend.
mintsOffBattlefield :: (Set.Set Keyword.Type.Keyword -> [a]) -> Bool -> Face.Face card -> Bool
mintsOffBattlefield mints granted face = granted || not (Foldable.null (mints (Face.keywordSet face)))

-- Does anything grant a keyword the roster `mints` answers for
-- (`keywordGrantInForce`)? mintsOffBattlefield's second disjunct, asked once
-- per walk.
mintingGrantInForce :: (Set.Set Keyword.Type.Keyword -> [a]) -> GameState.GameState -> Bool
mintingGrantInForce mints = keywordGrantInForce (not . Foldable.null . mints . Set.singleton)

-- Does anything write a modification handing out a keyword satisfying `p`? A
-- battlefield permanent's static ability, a stored effect (`storedWrites`), an
-- off-battlefield static ability (`elsewhereGrants`) or a sticker
-- (`stickerWrites`) -- the grantor disjuncts replacementsAffecting's gate
-- asks, for a gate that must decide whether to project a card off the
-- battlefield without projecting it.
keywordGrantInForce :: (Keyword.Type.Keyword -> Bool) -> GameState.GameState -> Bool
keywordGrantInForce p = grantInForce (grantsKeywordWhere p)

-- Does anything write a modification satisfying `writes`? keywordGrantInForce's
-- grantor disjuncts, for any modification.
grantInForce :: (Rewrite.Modification -> Bool) -> GameState.GameState -> Bool
grantInForce writes gs =
  Foldable.any (Foldable.any (Foldable.any writes . StaticAbility.modifications) . (\x -> View.staticAbilitiesOf x gs)) (Set.toList (GameState.battlefield gs))
    || storedWrites writes gs
    || elsewhereGrants writes gs
    || stickerWrites writes gs

-- CR 113.6k / 113.6m / 613.1f: does anything grant a keyword the roster
-- `mints` answers for (mintingGrantInForce), or a TRIGGERED ability outright?
-- The gate Parun.Engine.Event.Trigger's graveyard and exile scans take, in one
-- walk, before projecting a card whose ability face carries no trigger
-- functioning there. Kami of Mourning's perpetual grant to a card in a
-- graveyard is the second disjunct's producer, an ability that functions there
-- by CR 113.6m. A classification of the granted ability's KIND (CR 113.3),
-- never of what it does.
mintingOrTriggeredGrantInForce :: (Set.Set Keyword.Type.Keyword -> [a]) -> GameState.GameState -> Bool
mintingOrTriggeredGrantInForce mints =
  grantInForce
    ( \m -> case m of
        Modification.GainAbility (GrantedAbility.Triggered _) -> True
        _ -> grantsKeywordWhere (not . Foldable.null . mints . Set.singleton) m
    )

-- CR 611.2a: does any STORED continuous effect write a modification satisfying
-- `p`? gatherGiven's `stored` arm, and a disjunct of each of the two
-- battlefield-wide short-circuits -- replacementsAffecting's gate and
-- Parun.Engine.CombatRestriction.inForce's `anyMinted` -- whose other disjuncts
-- ask their grantor question of OBJECTS, where this arm is on no object's rules
-- text at all: a resolved spell or ability has left the stack and its effect
-- outlives it, so no walk of anybody's static abilities can find it.
--
-- Reads the SAME list gatherGiven's `stored` arm does, entire and expanded
-- through grantedDefiningParts, which is what makes it sound. CR 611.2c's locked
-- affected set is deliberately NOT consulted: deciding which permanents an
-- effect reaches means building the projection this gate exists to skip, so a
-- stored effect writing a minting modification gathers the whole board however
-- narrow its set. That over-trips and can never drop a row.
storedWrites :: (Rewrite.Modification -> Bool) -> GameState.GameState -> Bool
storedWrites p gs = Foldable.any (Foldable.any p . grantedDefiningParts . ContinuousEffect.modification) (StoredEffects.continuousEffects (GameState.stored gs))

-- Does any static ability functioning from a zone OTHER than the battlefield
-- write a modification satisfying `p`? storedWrites' sibling disjunct in both
-- gates, and the other half of what a walk of the permanents cannot reach: an
-- emblem's, a vanguard card's or a conspiracy's abilities function in the command
-- zone, where an emblem is neither a card nor a permanent and the two cards are
-- not permanents either (CR 114.4 / 114.5 / 902.7 / 313.2 / 315.3, the arm CR
-- 113.6p names), and CR 113.6b / 113.6f put a card's abilities to work from the stack, a graveyard, a
-- hand, a library or exile.
--
-- Sound because each arm reads the SAME list its walk in gatherGiven does.
-- The first three take functionsFromZone, a SUPERSET of what gatherGiven keeps
-- -- rule 113.6b's stated set answers the same either way, and where an ability
-- states no zone this admits it against gatherGiven's narrower default (rule
-- 113.6's card types on the stack, rule 113.6f's classification in a graveyard).
-- A superset costs the board one walk it did not need; a subset would drop a
-- rule 614.1 row. The two HIDDEN zones and exile narrow instead and cost nothing
-- for it: rule 113.6b's stated set is a
-- printed field, and an ability that states no zone is one gatherGiven's stating
-- walks cannot keep however `p` answers.
--
-- Walked on every replacement gather and every combat declaration, where the
-- command zone alone was nearly free. What that costs per card is mayStateZone's
-- printed-field read, the same bound gatherGiven's own stating walks carry; see
-- #1935, which measured those walks.
elsewhereGrants :: (Rewrite.Modification -> Bool) -> GameState.GameState -> Bool
elsewhereGrants p gs =
  let stateable = stateableIn gs
      stating = staticStating gs
      writes sa = Foldable.any p (StaticAbility.modifications sa)
      grants zone oid = case View.abilityFaceOfId oid gs of
        Nothing -> False
        Just face -> Foldable.any (\sa -> View.functionsFromZone zone sa && writes sa) (Face.staticAbilities face)
      grantsStating zone printings oid = case Game.lookupObject oid gs of
        Nothing -> False
        Just obj | not (mayStateZone printings obj) -> False
        Just obj -> case View.abilityFaceOf oid obj gs of
          Nothing -> False
          Just face -> Foldable.any (\sa -> statesZone zone sa && writes sa) (Face.staticAbilities face)
   in Foldable.any (grants Zone.Command) (Set.toList (GameState.command gs))
        || Foldable.any (grants Zone.Stack) (Game.allStacks gs)
        || Foldable.any (\oid -> maybe False (mayBearStatic gs) (Game.lookupObject oid gs) && grants Zone.Graveyard oid) (graveyardCards gs)
        || anyStatingCard stateable GameState.hand (stating Zone.Hand) (grantsStating Zone.Hand) gs
        || anyStatingCard stateable GameState.library (stating Zone.Library) (grantsStating Zone.Library) gs
        || Foldable.any (grantsStating Zone.Exile (stating Zone.Exile)) (Set.toList (GameState.exile gs))

-- Does a granted ability write a modification satisfying `p` once its new host
-- holds it? Only a STATIC one writes anything (CR 113.3d); the gates asking
-- this widen what is gathered, so a stored grant of one is read as its parts.
-- A regression fence: no card in the pool grants a static ability that grants
-- a keyword or a type.
grantedStaticWrites :: (Rewrite.Modification -> Bool) -> GrantedAbility.GrantedAbility Card.Type.Card -> Bool
grantedStaticWrites p g = case g of
  GrantedAbility.Static sa -> Foldable.any p (StaticAbility.modifications sa)
  GrantedAbility.Activated _ -> False
  GrantedAbility.Triggered _ -> False
  -- CR 613.11: a rule ability writes no Modification.
  GrantedAbility.Rules _ -> False
  GrantedAbility.Replacement _ -> False
  -- CR 613.10: nor does a player ability.
  GrantedAbility.Player _ -> False
  -- CR 601.2f: nor does a reduction of its own cost.
  GrantedAbility.SelfCostReduction _ -> False
  -- CR 118.9: nor does an alternative cost.
  GrantedAbility.SelfAlternativeCost _ -> False
  -- CR 609.4b: nor does a permission about the mana spent to cast it.
  GrantedAbility.SelfSpendManaAsThough _ -> False

-- Does this modification hand its affected objects a keyword satisfying `p`?
-- Exhaustive rather than a catch-all: a modification added later that also hands
-- out abilities would otherwise answer False and take its grantee out of the
-- gathered set, a MISSING row rather than a build failure.
grantsKeywordWhere :: (Keyword.Type.Keyword -> Bool) -> Rewrite.Modification -> Bool
grantsKeywordWhere p m = case m of
  Modification.GainKeyword k -> p k
  -- Hands out a keyword whose COST this function cannot compute -- it holds a
  -- modification and not the object receiving it. Answered with an unpayable
  -- cost (CR 118.6) rather than False, since every predicate this function is
  -- asked with classifies a keyword by its constructor (Keyword.permissionsFor,
  -- Keyword.mintsReplacement, Keyword.mintsCombatRestriction). False here would
  -- be a MISSING row -- fromGraveyardCard's CR 113.6f gate would stop offering a
  -- granted flashback cast at all.
  --
  -- A REGRESSION FENCE rather than a proved answer: the two mint predicates are
  -- False of these keywords whatever cost they carry, and fromGraveyardCard asks
  -- this of an ability on the GRAVEYARD CARD itself, where no card in the pool
  -- grants a computed flashback -- Lier grants one from the battlefield. So
  -- flipping this arm to False leaves the suite green.
  Modification.GainKeywordAtManaCost keyword -> p (Keyword.withCost keyword Nothing)
  -- Hands out CR 702.5a's enchant, which is not a Parun.Types.Keyword at all, so
  -- there is nothing here for `p` to be asked about.
  Modification.GainEnchant _ -> False
  -- Takes CR 702.5a's enchant away, and hands out nothing.
  Modification.LoseEnchant _ -> False
  Modification.GainCastingPermission _ -> False
  -- Hands out an ability, which is a keyword grant only when it is a static
  -- one whose own modifications grant one.
  Modification.GainAbility g -> grantedStaticWrites (grantsKeywordWhere p) g
  Modification.GainAbilitiesOfSource _ -> False
  -- The keywords are on the objects swept and not in the modification, so the
  -- designator answers where it writes one and True over-approximates where
  -- it names a family.
  Modification.GainKeywordsAmong designator _ _ -> case designator of
    KeywordDesignator.OfKeyword k -> p k
    KeywordDesignator.OfInstance k _ -> p k
    KeywordDesignator.OfFamily _ -> True
    KeywordDesignator.Printed _ -> True
  Modification.GainCardAbilities _ -> False
  -- Over-approximates: a lent keyword mints its activated abilities, and
  -- its triggered ones where it says so, and nothing else.
  Modification.GainLentKeyword lent -> p (LentKeyword.keyword lent)
  -- The sticker data is not in the modification, so True over-approximates.
  Modification.GainAbilitiesOfStickers _ -> True
  Modification.LoseAllAbilities _ -> False
  Modification.LoseNamedAbility _ -> False
  -- Take keywords AWAY, which is the opposite of what this asks.
  Modification.LoseKeyword _ -> False
  Modification.LoseKeywordFamily _ -> False
  Modification.CantHaveKeyword _ -> False
  Modification.SetBasePowerToughness {} -> False
  Modification.ModifyPowerToughness {} -> False
  Modification.LandSubtype {} -> False
  Modification.ChosenSubtype {} -> False
  Modification.CreatureSubtype {} -> False
  Modification.AddEverySubtype _ -> False
  Modification.LoseEverySubtype _ -> False
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> False
  Modification.Subtype {} -> False
  Modification.RemoveSubtype _ -> False
  Modification.CardType {} -> False
  Modification.LoseCardType _ -> False
  Modification.AddSupertype _ -> False
  Modification.RemoveSupertype _ -> False
  Modification.ChangeWord {} -> False
  Modification.ChosenColorWord -> False
  Modification.SetController _ -> False
  Modification.SetControllerToSource _ -> False
  Modification.Colors {} -> False
  Modification.ChosenColor _ -> False
  Modification.SwitchPowerToughness -> False
  -- CR 612.5 moves whatever keywords and replacement effects the other text box
  -- holds, which this function cannot see, onto a permanent whose own copiable
  -- values show none; True, since a wrong True costs only a projection. It opens
  -- replacementsAffecting's gate and Parun.Engine.CombatRestriction.inForce's,
  -- which the scenarios
  -- data/scenarios/projection/cr-612-5-anafenza-s-replacement-effect-moves-to-the-bears.json
  -- and cr-612-5-the-bears-keep-white-knight-s-protection-after-it-dies.json
  -- prove.
  Modification.ExchangeTextBoxes -> True
  Modification.AddNamesMatching _ -> False
  Modification.SetName _ -> False
  Modification.InsertNameWords _ -> False
  -- CR 612.6 copies whatever keywords the top card prints, which are asked
  -- about elsewhere: grantsMintingType opens replacementsAffecting's gate, and
  -- Parun.Engine.CombatRestriction reads fullTextOf. Its extra text is whole
  -- abilities, never a keyword.
  Modification.HasFullText _ -> False
  -- Neither marker hands out a Keyword, whatever the station one's name says.
  Modification.AssignCombatDamage _ -> False
  Modification.GrantsController _ -> False
  Modification.TapsCounting {} -> False
  Modification.AssignCombatDamageAs {} -> False
  Modification.Intensify _ -> False
  Modification.LoyaltyIsToughness -> False
  Modification.NotesExiled -> False
  Modification.LethalDamage _ -> False
  Modification.Goaded _ -> False

-- Does this modification write a card type or subtype that intrinsicReplacementsOf
-- mints an entry replacement from -- CR 306.5b's planeswalker, CR 310.4b's battle
-- or CR 715.3a's Saga?
--
-- grantsKeywordWhere's twin, and exhaustive for its reason: a modification added
-- later that also writes the type line would otherwise answer False and take its
-- grantee's intrinsic row out of the gathered set, a MISSING row rather than a
-- build failure.
--
-- CR 205.3h is why the Saga arm sits under Subtype rather than beside the
-- creature-type and land-type adds: Saga is an ENCHANTMENT type, and each of
-- those two arms names its own family, rule 205.3i's and rule 205.3m's (see
-- Parun.Types.Modification).
--
-- Either CardType mode answers -- CR 205.1a's replacement leaves the object
-- holding the new card type exactly as CR 205.1b's addition does.
--
-- ONLY the Subtype arm is proved by a board (Parun.SagaSpec's granted-Saga
-- entry). The card-type arm and the ChangeWord one are REGRESSION FENCES: every
-- CardType in `data/cards` writes artifact, creature, enchantment or land, and every text changer in the pool swaps a
-- colour word, a basic land type or a creature type -- the Scryfall query
-- Parun.Types.Modification's Subtype records. All three are kept because this
-- predicate only ever WIDENS what is gathered, so a wrong True costs a projection
-- and a wrong False loses a rule 614.1c row.
grantsMintingType :: Rewrite.Modification -> Bool
grantsMintingType m = case m of
  Modification.Subtype _ subtype -> subtype == Subtype.Type.Saga
  -- The removal grants nothing, LoseCardType's reason below.
  Modification.RemoveSubtype _ -> False
  Modification.ChangeWord (ChangeWord.MkChangeWord _ to) -> to == TextWord.SubtypeWord Subtype.Type.Saga
  -- Every word it writes is a colour word.
  Modification.ChosenColorWord -> False
  Modification.CardType _ cardType -> mintingCardType cardType
  -- The REMOVAL grants nothing, so it mints no CR 614.1c row however minting the
  -- type it takes away is.
  Modification.LoseCardType _ -> False
  Modification.GainKeyword _ -> False
  Modification.GainKeywordAtManaCost _ -> False
  Modification.GainEnchant _ -> False
  Modification.LoseEnchant _ -> False
  Modification.GainCastingPermission _ -> False
  -- A granted static ability's own parts, grantsKeywordWhere's reason.
  Modification.GainAbility g -> grantedStaticWrites grantsMintingType g
  Modification.GainAbilitiesOfSource _ -> False
  Modification.GainKeywordsAmong {} -> False
  Modification.GainCardAbilities _ -> False
  Modification.GainLentKeyword _ -> False
  Modification.GainAbilitiesOfStickers _ -> False
  Modification.LoseAllAbilities _ -> False
  Modification.LoseNamedAbility _ -> False
  Modification.LoseKeyword _ -> False
  Modification.LoseKeywordFamily _ -> False
  Modification.CantHaveKeyword _ -> False
  Modification.SetBasePowerToughness {} -> False
  Modification.ModifyPowerToughness {} -> False
  Modification.LandSubtype {} -> False
  Modification.ChosenSubtype {} -> False
  Modification.CreatureSubtype {} -> False
  Modification.AddEverySubtype _ -> False
  Modification.LoseEverySubtype _ -> False
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> False
  Modification.AddSupertype _ -> False
  Modification.RemoveSupertype _ -> False
  Modification.SetController _ -> False
  Modification.SetControllerToSource _ -> False
  Modification.Colors {} -> False
  Modification.ChosenColor _ -> False
  Modification.SwitchPowerToughness -> False
  -- CR 612.5: the exchange leaves the type line alone.
  Modification.ExchangeTextBoxes -> False
  Modification.AddNamesMatching _ -> False
  Modification.SetName _ -> False
  Modification.InsertNameWords _ -> False
  -- Writes whatever type line the top card prints, which this function cannot
  -- see; True, since a wrong True costs only a projection. It is also what
  -- opens replacementsAffecting's gate to the top card's replacement effects,
  -- which the scenario
  -- data/scenarios/projection/cr-612-6-the-shapeshifter-as-anafenza-exiles-bob-s-dying-creature.json
  -- proves.
  Modification.HasFullText _ -> True
  -- Neither marker writes a card type or subtype.
  Modification.AssignCombatDamage _ -> False
  Modification.GrantsController _ -> False
  Modification.TapsCounting {} -> False
  Modification.AssignCombatDamageAs {} -> False
  Modification.Intensify _ -> False
  Modification.LoyaltyIsToughness -> False
  Modification.NotesExiled -> False
  Modification.LethalDamage _ -> False
  Modification.Goaded _ -> False

-- CR 614.1 / 613.1f: does this modification hand its affected objects a quoted
-- replacement ability? replacementsAffecting's grantor disjunct for a GRANTED
-- row.
grantsReplacement :: Rewrite.Modification -> Bool
grantsReplacement = grantsAbilityWhere (\g -> case g of GrantedAbility.Replacement _ -> True; _ -> False)

-- CR 613.10 / 613.1f: does this modification hand its affected objects a quoted
-- player ability? grantsPlayerAbilityAnywhere's grantor question.
grantsPlayerAbility :: Rewrite.Modification -> Bool
grantsPlayerAbility m = case m of
  -- CR 602.1b: a lend brings its abilities' cost instructions (lentCostRows).
  Modification.GainCardAbilities _ -> True
  _ -> grantsAbilityWhere (\g -> case g of GrantedAbility.Player _ -> True; _ -> False) m

-- CR 613.10: can any permanent hold a GRANTED player ability right now? The
-- short-circuit in front of Parun.Engine.PlayerEffect's read of
-- ProjectedCharacteristics.grantedPlayerAbilities, which costs a whole-board
-- projection. Asked of the grantors -- battlefield static abilities, stored
-- effects and static abilities in other zones -- for replacementsAffecting's
-- reason: who a static ability reaches is not known without that projection.
grantsPlayerAbilityAnywhere :: GameState.GameState -> Bool
grantsPlayerAbilityAnywhere gs =
  Foldable.any (Foldable.any (Foldable.any grantsPlayerAbility . StaticAbility.modifications) . (\x -> View.staticAbilitiesOf x gs)) (Set.toList (GameState.battlefield gs))
    || storedWrites grantsPlayerAbility gs
    || elsewhereGrants grantsPlayerAbility gs

-- CR 613.11 / 613.1f: does this modification hand its affected objects a
-- quoted rule ability? grantsRuleAbilityAnywhere's grantor question.
grantsRuleAbility :: Rewrite.Modification -> Bool
grantsRuleAbility = grantsAbilityWhere (\g -> case g of GrantedAbility.Rules _ -> True; _ -> False)

-- CR 613.11: can the layer fold have recorded a rule ability on any permanent
-- right now? grantsPlayerAbilityAnywhere's short-circuit, asked of the same
-- grantors, in front of grantedRuleAbilities' read of
-- ProjectedCharacteristics.grantedRuleAbilities.
grantsRuleAbilityAnywhere :: GameState.GameState -> Bool
grantsRuleAbilityAnywhere gs =
  Foldable.any (Foldable.any (Foldable.any grantsRuleAbility . StaticAbility.modifications) . (\x -> View.staticAbilitiesOf x gs)) (Set.toList (GameState.battlefield gs))
    || storedWrites grantsRuleAbility gs
    || elsewhereGrants grantsRuleAbility gs

-- Does this modification hand its affected objects a quoted ability `p` holds
-- of? grantsMintingType's shape, and exhaustive for grantsKeywordWhere's
-- reason. GainAbilitiesOfSource never reaches a stored effect (Resolve.Common's
-- expandGrant turns it into GainKeyword and GainAbility arms first), and
-- GainKeywordsAmong hands out keywords, never a quoted ability.
grantsAbilityWhere :: (GrantedAbility.GrantedAbility Card.Type.Card -> Bool) -> Rewrite.Modification -> Bool
grantsAbilityWhere p m = case m of
  -- A granted static ability's own parts count too, grantsKeywordWhere's
  -- reason.
  Modification.GainAbility g -> p g || grantedStaticWrites (grantsAbilityWhere p) g
  Modification.Subtype {} -> False
  Modification.RemoveSubtype _ -> False
  Modification.ChangeWord _ -> False
  Modification.ChosenColorWord -> False
  Modification.CardType {} -> False
  Modification.LoseCardType _ -> False
  Modification.GainKeyword _ -> False
  Modification.GainKeywordAtManaCost _ -> False
  Modification.GainEnchant _ -> False
  Modification.LoseEnchant _ -> False
  Modification.GainCastingPermission _ -> False
  Modification.GainAbilitiesOfSource _ -> False
  Modification.GainKeywordsAmong {} -> False
  Modification.GainCardAbilities _ -> False
  Modification.GainLentKeyword _ -> False
  -- The sticker data is not in the modification, so True over-approximates.
  Modification.GainAbilitiesOfStickers _ -> True
  Modification.LoseAllAbilities _ -> False
  Modification.LoseNamedAbility _ -> False
  Modification.LoseKeyword _ -> False
  Modification.LoseKeywordFamily _ -> False
  Modification.CantHaveKeyword _ -> False
  Modification.SetBasePowerToughness {} -> False
  Modification.ModifyPowerToughness {} -> False
  Modification.LandSubtype {} -> False
  Modification.ChosenSubtype {} -> False
  Modification.CreatureSubtype {} -> False
  Modification.AddEverySubtype _ -> False
  Modification.LoseEverySubtype _ -> False
  Modification.SetCreatureSubtypesOfLastCardExiledWith _ -> False
  Modification.AddSupertype _ -> False
  Modification.RemoveSupertype _ -> False
  Modification.SetController _ -> False
  Modification.SetControllerToSource _ -> False
  Modification.Colors {} -> False
  Modification.ChosenColor _ -> False
  Modification.SwitchPowerToughness -> False
  Modification.ExchangeTextBoxes -> False
  Modification.AddNamesMatching _ -> False
  Modification.SetName _ -> False
  Modification.InsertNameWords _ -> False
  -- The extra text is the one quoted ability this arm hands out.
  Modification.HasFullText ft -> Foldable.any (\g -> p g || grantedStaticWrites (grantsAbilityWhere p) g) (FullText.alsoHas ft)
  Modification.AssignCombatDamage _ -> False
  Modification.GrantsController _ -> False
  Modification.TapsCounting {} -> False
  Modification.AssignCombatDamageAs {} -> False
  Modification.Intensify _ -> False
  Modification.LoyaltyIsToughness -> False
  Modification.NotesExiled -> False
  Modification.LethalDamage _ -> False
  Modification.Goaded _ -> False

-- CR 306.5b / 310.4b: the card types intrinsicReplacementsOf mints a CR 614.1c row
-- from. Rule 715.3a's Saga is a SUBTYPE and so is asked one function up.
mintingCardType :: CardType.CardType -> Bool
mintingCardType cardType = cardType == CardType.Planeswalker || cardType == CardType.Battle

-- | CR 603.1 / 603.7: the triggered abilities `lender`'s characteristics `pc`
-- list, and the delayed abilities they arm by name, each titled for `lender`
-- (Binding.acquiredFrom), so an acquired ability reads its own card's delayed
-- abilities (Binding.delayedAsRead). What Modification.GainCardAbilities lends
-- and what Create.triggeredAbilitiesOf writes into a token's text.
lentTriggersOf :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> ([TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)], Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)))
lentTriggersOf lender pc =
  let titled t = t {TriggeredAbility.name = Just (Binding.acquiredFrom lender (TriggeredAbility.name t))}
   in (fmap titled (PC.triggeredAbilities pc), Map.mapKeys (Binding.acquiredFrom lender . Just) (fmap titled (PC.delayedAbilities pc)))

-- CR 603 / 613 layer 6: an object's printed-and-granted triggered abilities
-- after the layer system. A Humility'd creature has none.
--
-- Not the whole list: rule 702's minted ones come from mintedTriggeredAbilitiesOf
-- below, and a reader wanting every triggered ability must add them.
triggeredAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
triggeredAbilitiesOf oid gs = PC.triggeredAbilities (project oid gs)

-- The other half of that list: the triggered abilities rule 702 MINTS from a
-- finished projection's keyword counts, a lending card's keywords
-- (PC.lentKeywords) after its own. No CR 612 text change reaches what the
-- mint writes: those words are the rule's, which CR 207.2a's reminder text only
-- summarizes, and a keyword's own written word (champion's quality) was already
-- swapped at layer 3 (CR 702.1, 612.1).
mintedTriggeredAbilitiesOf :: PC.ProjectedCharacteristics -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
mintedTriggeredAbilitiesOf pc = Keyword.triggeredAbilitiesOf (Keyword.withPrintedPayments (PC.rewordedKeywords pc) (PC.keywords pc)) <> Keyword.lentTriggeredAbilitiesOf (PC.lentKeywords pc)

-- CR 702.5a / 613 layer 6: the object's enchant abilities after the fold --
-- printed and granted together, which is what Modification.GainEnchant exists to
-- reach. Folded into CR 702.5c's single slot by Parun.Engine.Card.foldEnchant at
-- each reader.
--
-- No `enchantGiven` sibling beside it, where subtypesOf and cardTypesOf have one:
-- the caller that holds a pre-pass is Parun.Engine.Sba, and it reads PC.enchant out
-- of that map directly rather than asking for a projection it already has.
enchantOf :: ObjectId.ObjectId -> GameState.GameState -> [TargetSlot.TargetSlot]
enchantOf oid gs = PC.enchant (project oid gs)

subtypesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Subtype.Type.Subtype
subtypesOf = subtypesGiven Map.empty

subtypesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set Subtype.Type.Subtype
subtypesGiven pcs oid gs = PC.subtypes (projectGiven pcs oid gs)

-- CR 201.1 / 707.2: the object's projected names -- a Clone's is the name it
-- copied. Plural for CR 709's several, and EMPTY for CR 708.2a's none.
namesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardName.CardName
namesOf oid = PC.names . project oid

-- CR 709.4a: an object has the chosen name if one of its names is it -- so a
-- Room with both doors open does not have its combined Face's rendering.
hasName :: CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> Bool
hasName name oid gs = Set.member name (namesOf oid gs)

-- CR 205.4: the object's projected supertypes, the sibling of subtypesOf.
supertypesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Supertype.Supertype
supertypesOf = supertypesGiven Map.empty

-- The same supertypes against a pre-projected board.
supertypesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set Supertype.Supertype
supertypesGiven pcs oid gs = PC.supertypes (projectGiven pcs oid gs)

cardTypesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardType.CardType
cardTypesOf = cardTypesGiven Map.empty

cardTypesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set CardType.CardType
cardTypesGiven pcs oid gs = PC.cardTypes (projectGiven pcs oid gs)

-- CR 613.1d: creature-ness is the projected card-type question. An
-- Opalescence'd enchantment is a creature.
isCreatureOf :: ObjectId.ObjectId -> GameState.GameState -> Bool
isCreatureOf = isCreatureGiven Map.empty

isCreatureGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Bool
isCreatureGiven pcs oid gs = Set.member CardType.Creature (cardTypesGiven pcs oid gs)

-- CR 613.1d again, for CR 115.4's "any target" pool and CR 120.3c's loyalty
-- removal.
isPlaneswalkerOf :: ObjectId.ObjectId -> GameState.GameState -> Bool
isPlaneswalkerOf = isPlaneswalkerGiven Map.empty

isPlaneswalkerGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Bool
isPlaneswalkerGiven pcs oid gs = Set.member CardType.Planeswalker (cardTypesGiven pcs oid gs)

-- CR 120.3: "damage may have one or more of the following results, depending on
-- ... the characteristics of the damage's recipient". ONE OR MORE, and the
-- characteristics are the recipient's -- so the results damage to a permanent has
-- are keyed to the set of CR 120.1a card types it has, not to a single choice
-- among them. This is that set, narrowed to the three card types CR 120.1a admits
-- and CR 120.3c/120.3e/120.3h give results to.
--
-- A permanent really can hold two of them at once: Liquimetal Coating makes Jace
-- Beleren an artifact "in addition to its other types" and March of the Machines
-- then makes that noncreature artifact an artifact creature, both under CR
-- 205.1b's retention clause, leaving a 3/3 artifact creature planeswalker that is
-- owed CR 120.3c AND CR 120.3e off one damage event. Parun.DamageSpec's
-- CreatureAndPlaneswalker group is the proof.
--
-- The recipient's own TAG is unioned in rather than replaced by the projection,
-- and the union is what keeps this from ever taking a result away. The tag is the
-- classification made where the recipient was built -- CR 510.1b's combat
-- recipient, CR 601.2c's chosen target -- and it is the only reading left for a
-- permanent that is no longer there to be projected, which is CR 608.2h's last
-- known information. The projection is what CR 120.3 actually asks for and what
-- one tag cannot express.
--
-- Empty for a player, who is CR 120.3a/120.3b's business and has no card types at
-- all, and for a ToObject naming nothing (CR 608.2h) or naming a permanent that
-- is none of the three (CR 120.1a's "can't").
damagedCardTypes :: GameState.GameState -> Recipient.Recipient -> Set.Set CardType.CardType
damagedCardTypes gs recipient =
  let tagged = case recipient of
        Recipient.ToCreature _ -> Set.singleton CardType.Creature
        Recipient.ToPlaneswalker _ -> Set.singleton CardType.Planeswalker
        Recipient.ToBattle _ -> Set.singleton CardType.Battle
        Recipient.ToObject _ -> Set.empty
        Recipient.ToPlayer _ -> Set.empty
        Recipient.ToPile _ -> Set.empty
      projected = case Recipient.objectOf recipient of
        Nothing -> Set.empty
        Just oid -> Set.intersection Count.damageableCardTypes (cardTypesOf oid gs)
   in Set.union tagged projected

-- CR 613.1d a third time, for CR 115.4's fourth kind of "any target" and CR
-- 120.3h's defense-counter removal.
isBattleOf :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBattleOf = isBattleGiven Map.empty

isBattleGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Bool
isBattleGiven pcs oid gs = Set.member CardType.Battle (cardTypesGiven pcs oid gs)

-- The same question against a PRECOMPUTED candidate list rather than a
-- pre-projected board: cheaper for a caller asking about a handful of objects.
isCreatureFrom :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> Bool
isCreatureFrom cands oid gs = Set.member CardType.Creature (PC.cardTypes (projectFrom cands oid gs))

-- CR 613.1d for the battle card type, off the same precomputed candidate list:
-- Parun.Engine.Combat.removeChanged asks it of the handful of permanents in
-- combat, against the gather it already took for isCreatureFrom.
isBattleFrom :: [Gathered] -> ObjectId.ObjectId -> GameState.GameState -> Bool
isBattleFrom cands oid gs = Set.member CardType.Battle (PC.cardTypes (projectFrom cands oid gs))

-- Membership, which DISCARDS the count -- right for every keyword whose extra
-- instances the rules call redundant (CR 702.3c). totalToxic is the other shape.
hasKeyword :: Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
hasKeyword = hasKeywordGiven Map.empty

hasKeywordGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
hasKeywordGiven pcs keyword oid gs = Map.member keyword (keywordsGiven pcs oid gs)

-- Rule 702.164b: a creature's total toxic value (Keyword.totalValue).
totalToxic :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
totalToxic oid gs = Keyword.totalValue KeywordFamily.Toxic (keywordsOf oid gs)

-- The battlefield permanents a player controls (CR 108.4). Computes the grant
-- list ONCE and threads it, which is linear rather than quadratic.
controls :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
controls pid gs = controlsGiven (View.controlGrants gs) pid gs

-- controls with the grant list PRECOMPUTED, so a caller that then asks
-- controllerOfGiven about the permanents keeps from rebuilding it per candidate.
controlsGiven :: [View.ControlGrant] -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
controlsGiven grants pid gs =
  filter (\oid -> View.controllerOfGiven grants oid gs == Just pid) (Set.toList (GameState.battlefield gs))

-- CR 800.4a: does this stored effect give `pid` control of an object?
-- SetController's payload IS the player who gains control.
givesControlTo :: PlayerId.PlayerId -> ContinuousEffect.ContinuousEffect Card.Type.Card -> Bool
givesControlTo pid eff = case ContinuousEffect.modification eff of
  Modification.SetController who -> who == pid
  -- Names no player, so it cannot be classified from the effect alone: its
  -- player is the source's current controller (CR 109.5) or a designation's
  -- current holder (CR 726.5).
  Modification.SetControllerToSource _ -> False
  _ -> False
