{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Oracle.Syntax against the pool: what it reads in each card's
-- stamped text is what the card's data, written by hand and tested by play,
-- says, and no more where the whole text is read. A disagreement is a wrong
-- reading or a wrong card. Covers Parun.Ingest.Meaning and Parun.Ingest.Reading
-- too.
module Parun.OracleReadingSpec where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.IO as Text.IO
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.Keyword as Engine.Keyword
import qualified Parun.Ingest.Meaning as Meaning
import qualified Parun.Ingest.Reading as Reading
import qualified Parun.Json.Value as Value
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Ability as Ability
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Melding as Melding
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Section as Section
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Oracle.Trigger
import qualified Parun.Registry as Registry
import qualified Parun.Slug as Slug
import qualified Parun.Spec as Spec
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CompanyCount as CompanyCount
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Unblocking as Unblocking
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | What the pool-wide cases here and in Parun.IngestSpec ask of one card, whose
-- readings are let go once it is answered: they are most of what a run would
-- otherwise hold, and reading them most of what it does.
data Surveyed = MkSurveyed
  { slug :: String,
    -- | The passages read as what the card does not do, and what it does that
    -- they leave out.
    misreadAt :: [Text.Text],
    -- | The passages read two ways.
    twofold :: [Text.Text],
    -- | The passages no wording of whose reading is read the same again.
    unstable :: [Text.Text],
    -- | How the card's readings are worded, if it is read in full.
    fidelity :: Maybe Oracle.Fidelity,
    -- | If the card renders, the pieces of each face's text beside those rendered,
    -- where they disagree.
    disagreements :: Maybe [(Maybe [Text.Text], Maybe [Text.Text])]
  }

-- | The pool in 'Spec.parts', each a name and the slugs in it.
type Survey = [(String, String -> Bool, [Surveyed])]

surveyed :: [(FilePath, Either Text.Text Card.Card)] -> Survey
surveyed corpus =
  let slugged = fmap (\card -> (Text.unpack (Slug.unwrap (Registry.filedAs card)), card)) (Maybe.mapMaybe Registry.referenceCard corpus)
      -- A part is answered whole, so that none of it waits on what it was read from.
      answered :: [(String, Card.Card)] -> [Surveyed]
      answered = Foldable.foldr (\each rest -> let c = uncurry answer each in seq c (seq rest (c : rest))) []
   in fmap (\(part, within) -> (part, within, answered (filter (within . fst) slugged))) Spec.parts

-- | Evaluated as deep as it goes, but for disagreements, which are none.
answer :: String -> Card.Card -> Surveyed
answer name card =
  let scoped = fmap (\face -> (Oracle.scopeOf face, face)) (Card.faces card)
      heard = fmap (\(scope, face) -> forced (Oracle.readingsIn scope face)) scoped
      -- Every reading found at once: one left unlooked for keeps all the parser tried.
      forced passages = Foldable.foldr (\(_, found) rest -> seq (Foldable.length found) rest) passages passages
      every xs = Foldable.foldr seq xs xs
      faces = zip (fmap Reflexive.inlinedFace (Foldable.toList (Card.faces card))) (Foldable.toList heard)
      wrong = every (Foldable.concatMap (\((scope, _), (face, passages)) -> misread scope face passages <> unsaid scope face passages) (zip (Foldable.toList scoped) faces))
      double = every $ do
        (_, passages) <- faces
        (passage, readings) <- passages
        Monad.guard (not (Foldable.null (drop 1 readings)) && Foldable.length (ListUtils.nubOrdOn Meaning.said readings) > 1)
        pure passage
      changed = every $ do
        ((scope, _), passages) <- zip (Foldable.toList scoped) (Foldable.toList heard)
        (passage, said : _) <- passages
        -- The box beside a station symbol is not in its text.
        let reading = Ability.boxedBy (const Nothing) said
            wordings = fmap (Normalise.nounReferences . Text.toLower) (Ability.nearest passage (\s -> Ability.wordings id s reading) scope)
            -- The passage itself is read as it was.
            again wording = wording == passage || Maybe.listToMaybe (Ability.parse scope wording) == Just reading
        Monad.guard (not (Foldable.any again wordings))
        pure passage
      standing = Oracle.standing card faces
      disagreeing = fmap (Foldable.concatMap disagreement . zip3 (Foldable.toList (Card.faces card)) (Foldable.toList heard) . Foldable.toList) (Reading.renderingOf card heard)
      disagreement (face, passages, (called, each)) = do
        let text = Face.oracleText face
        Monad.guard (maybe True (\t -> not (Oracle.wordedAs face t each)) text)
        pure (fmap (Normalise.normalise (Face.typeLine face) called) text, fmap (Normalise.normalise (Face.typeLine face) called) (Oracle.renderFace (Reading.asRead passages face)))
   in seq wrong . seq double . seq changed . seq (maybe 0 fromEnum standing) . seq (fmap Foldable.length disagreeing == Just 0) $
        MkSurveyed {slug = name, misreadAt = wrong, twofold = double, unstable = changed, fidelity = standing, disagreements = disagreeing}

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> [(FilePath, Either Text.Text Card.Card)] -> Survey -> n ()
spec s dataRoot corpus survey = Spec.describe s "Parun.Oracle.Syntax" $ do
  let cards = Maybe.mapMaybe Registry.referenceCard corpus
      -- Read one way and worded the same among others.
      inWording scope text = do
        let read_ = Ability.parse scope (Text.toLower (Text.pack text))
        Spec.assertEqWith s text (Foldable.length read_) 1
        Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) scope) read_) (text <> ": worded otherwise")

  Foldable.for_ survey $ \(part, within, whole) -> Spec.describe s part $ do
    let misreadings = Map.fromList (filter (not . Foldable.null . snd) (fmap (\c -> (slug c, misreadAt c)) whole))
        directory = Registry.rootIn dataRoot <> "/../oracle-misread"
        -- The cards of this part with a file in a directory of the data, which git
        -- does not keep empty.
        markers name = do
          let path = Registry.rootIn dataRoot <> "/../" <> name
          exists <- Directory.doesDirectoryExist path
          files <- if exists then Directory.listDirectory path else pure []
          pure (Set.fromList (filter within (fmap (\file -> maybe file Text.unpack (Text.stripSuffix (Text.pack ".txt") (Text.pack file))) files)))

    -- Each exception is a file of its own, data/oracle-misread/SLUG.txt, holding
    -- the reason, so that parallel branches cannot conflict.
    Spec.it s "what the text of each card says is what the card does, but for those listed" $ do
      files <- Directory.listDirectory directory
      listed <- fmap (Map.filterWithKey (\name _ -> within name) . Map.fromList) . Traversable.for files $ \file -> do
        reason <- Text.IO.readFile (directory <> "/" <> file)
        pure (Maybe.maybe file Text.unpack (Text.stripSuffix (Text.pack ".txt") (Text.pack file)), Text.strip reason)
      Spec.assertEqWith s "misread, but unlisted" (Map.toList (Map.difference misreadings listed)) []
      Spec.assertEqWith s "listed, but read rightly or no pool card" (Map.keys (Map.difference listed misreadings)) []
      Spec.assertEqWith s "listed with no reason" (Map.keys (Map.filter Text.null listed)) []

    -- 'Reading.card' writes no card whose text could mean two things.
    Spec.it s "no text is read two ways" $ do
      Spec.assertEq s (Foldable.concatMap (\c -> fmap ((,) (slug c)) (twofold c)) whole) []

    -- parse (render (parse text)) = parse text. Weaker than the case above, which
    -- it covers what that one cannot: what no card's data says.
    Spec.it s "each text read is worded so as to be read the same again" $ do
      Spec.assertEq s (Foldable.concatMap (\c -> fmap ((,) (slug c)) (unstable c)) whole) []

    -- render (parse text) = text, over every card whose whole text is read: some
    -- wording is the text, not always the first, since Oracle text has more than
    -- one way to say what card data writes in one ("each creature you control
    -- gets", "creatures you control get"). A card meeting only the case above has
    -- an empty marker, data/oracle-reworded/SLUG.txt, which `parun oracle` syncs
    -- with a count of each kind; one no longer needed may stay, as
    -- data/oracle-unrendered's may.
    Spec.it s "a text read in full is one of the wordings of what it says, but for those listed" $ do
      let full = Maybe.mapMaybe (\c -> fmap ((,) (slug c)) (fidelity c)) whole
      listed <- markers "oracle-reworded"
      Spec.assertBool s (not (Foldable.null full)) "no card is read in full"
      Spec.assertEqWith s "reworded, but unlisted (run `parun oracle`)" (filter (\name -> Set.notMember name listed) (fmap fst (filter ((== Oracle.Reworded) . snd) full))) []
      Spec.assertEqWith s "listed, but no pool card (run `parun oracle`)" (Set.toList (Set.difference listed (Set.fromList (fmap slug whole)))) []

    -- A card whose text is read in full renders, but where its data is written as
    -- something else, for the reason data/oracle-misread gives.
    Spec.it s "a card read in full renders, but for those that say otherwise" $ do
      unrendered <- markers "oracle-unrendered"
      otherwise_ <- markers "oracle-misread"
      let silent = do
            c <- filter ((\name -> Set.member name unrendered && Set.notMember name otherwise_) . slug) whole
            Monad.guard (Maybe.isJust (fidelity c) && Maybe.isNothing (disagreements c))
            pure (slug c)
      Spec.assertEq s silent []

  -- docs/agents/card-data-tools.md says what earns an entry.
  Spec.describe s "the phrase book" $ do
    let phrases = fmap PhraseBook.phrase PhraseBook.entries
        -- Each face beside its text in lower case, which every phrase is looked for in.
        faced = foldMap (\card -> fmap (\face -> (card, face, Text.toLower (Foldable.fold (Face.oracleText face)))) (Foldable.toList (Card.faces card))) cards
        -- The passages are looked at only of a face holding what is beside the "~".
        holding wording = do
          let pieces = Text.splitOn (Text.pack Reference.self) wording
          (card, face, said) <- faced
          Monad.guard (Foldable.all (\piece -> Text.isInfixOf piece said) pieces)
          Monad.guard (Foldable.any (Text.isInfixOf wording . less wording) (Oracle.passages face))
          pure card
        -- What a longer phrase says is not said by one it holds.
        less wording passage = Foldable.foldr (\each -> Text.replace each (Text.pack "|")) passage (filter (\each -> each /= wording && Text.isInfixOf wording each) (fmap Text.toLower phrases))
        unreadWithout forgone card = do
          face <- Foldable.toList (Card.faces card)
          (passage, []) <- Oracle.readingsIn (Oracle.scopeOf face) {Scope.forgone = forgone} face
          pure passage

    Spec.it s "holds each phrase once" $
      Spec.assertEq s (ListUtils.nubOrd phrases) phrases

    -- A phrase two cards share belongs in the grammar.
    Foldable.for_ phrases $ \each -> Spec.it s ("one card alone needs: " <> Text.unpack each) $ do
      let users = holding (Text.toLower each)
      Spec.assertEqWith s "cards that say it" (Foldable.length users) 1
      Spec.assertEqWith s "not read, for all that it is" (foldMap (unreadWithout Nothing) users) []
      Spec.assertBool s (not (Foldable.null (foldMap (unreadWithout (Just each)) users))) "read without it"

    Spec.it s "gives way to a wording of the grammar's that reads the same text" $ do
      let number literal n = Grammar.exactly literal (n :: Integer)
          both_ = Grammar.rather (number "a" 1) (Grammar.choice [number "a" 2, number "ab" 3])
      Spec.assertEq s (fmap (fmap fst . Grammar.readings both_ () . Text.pack) ["a", "ab"]) [[1], [3]]

  -- A card built from its printed face alone (Parun.Ingest.Reading): one card
  -- per kind of thing the reading builds.
  Spec.it s "reads a card in full from what is printed on it" $ do
    let wanted = ["Adarkar Wastes", "Loot, the Pathfinder", "Aurelia's Vindicator", "Nightmare", "Glorious Anthem", "Raise the Alarm", "Pacifism", "Stormcarved Coast", "Crystal Rod", "Honorbound Page // Forum's Favor", "Char-Rumbler", "Carnage Tyrant", "Endless One", "Juggernaut", "Exploration", "Paralyzing Grasp", "Unstable Mutation", "Skyrider Elf", "Architect of the Untamed", "Glowing One", "Skyline Despot", "Aarakocra Sneak", "Feywild Caretaker", "Ancestral Vision", "Moonsnare Specialist", "Argivian Phalanx", "Saiba Cryptomancer", "Glacial Ray", "Chartooth Cougar", "Mockery of Nature", "Overlord of the Boilerbilges", "Nova Chaser", "Patron of the Akki", "Steelclaw Lance", "Caprichrome", "Guardian of the Guildpact", "Fling", "Skeletal Scrying", "Toxic Deluge", "Bone Shards", "Bogslither's Embrace", "Benevolent River Spirit", "Daring Buccaneer", "Skaab Goliath", "Stone Retrieval Unit", "Mintstrosity", "Glittermonger", "Forecasting Fortune Teller", "Cartographer's Companion", "Blood Servitor", "Sami's Curiosity", "Break Down", "Slithering Cryptid", "Wavesifter", "Cenote Scout", "Hypnotic Grifter", "Eyes of Gitaxias", "Relentless Advance", "Primordial Gnawer", "Skitter Eel", "Arbor Colossus", "Dromoka's Gift", "Earthbending Lesson", "Manifest Dread", "Azorius Arrester", "Wake the Reflections", "Gitaxian Anatomist", "Pop Quiz", "All of History, All at Once", "Lake-town Lookout", "Veteran Dungeoneer", "Deadbeat Attendant", "Line Cutter", "Claim the Precious", "Time Walk", "Revel in Riches", "Alloy Golem", "Order of the Stars", "Voice of All", "Coldsteel Heart", "Obelisk of Urd", "Thriving Bluff", "Meddling Mage", "Pithing Needle", "True-Name Nemesis", "Shared Triumph", "Cho-Manno's Blessing", "Benevolent Blessing", "Traveler's Cloak", "Sewer Nemesis", "Conspiracy", "Urza's Incubator", "Cloud Key", "Council of the Absolute", "Lurebound Scarecrow", "Pentarch Paladin", "Doom Cannon", "Iona, Shield of Emeria", "Xenograft", "Entropic Specter", "Curse of Wizardry", "Black Dragon Gate", "Canker Abomination", "Arrest", "Lithobraking", "Ahn-Crop Crasher", "Mogg Maniac", "Necropolis Regent", "Luminous Rebuke", "Edgewalker", "Heartstone", "Bureau Headmaster", "Ghalta, Primal Hunger", "Deadly Alliance", "Melek, Reforged Researcher", "Heartwood Storyteller Avatar", "Focus the Mind", "Walker of Secret Ways", "Mayael the Anima", "Silhana Wayfinder", "Descendant of Soramaro", "Natural Selection", "Thoughtpicker Witch", "Lurking Informant", "Risen Reef", "Aya of Alexandria", "Desynchronization", "Vraska, Golgari Queen", "Ob Nixilis Reignited", "Garruk, Cursed Huntsman", "Student of Warfare", "Zulaport Enforcer", "Lighthouse Chronologist", "Uthros Research Craft", "Dawnsire, Sunstar Dreadnought", "U.S.S. Prometheus, Prototype", "Kavaron, Memorial World", "History of Benalia", "Summon: Primal Garuda", "Banisher Priest", "Journey to Nowhere", "Reckless Waif // Merciless Predator", "Baithook Angler // Hook-Haunt Drifter", "Captive Weird // Compleated Conjurer", "Ulrich of the Krallenhorde // Ulrich, Uncontested Alpha", "Befriending the Moths // Imperial Moth", "Garland, Knight of Cornelia // Chaos, the Endless", "Jecht, Reluctant Guardian // Braska's Final Aeon", "Oteclan Landmark // Oteclan Levitator", "Arlinn Kord // Arlinn, Embraced by the Moon", "Pinnacle Monk // Mystic Peak", "Barkchannel Pathway // Tidechannel Pathway", "Assault // Battery", "Claim // Fame", "Bottomless Pool // Locker Room", "Glassworks // Shattered Yard", "Orochi Eggwatcher // Shidako, Broodmistress", "Aquatic Alchemist // Bubble Up", "Sagu Wildling // Roost Seek", "Midnight Scavengers", "Stingerquill Voxmancer // Vicious Verse", "Extravagant Spirit", "In the Eye of Chaos", "Death's Shadow", "Gaea's Avenger", "Accumulated Knowledge", "Exsanguinate", "Mage-Ring Network", "Cavalier of Flame", "Propaganda", "Big Mother Mouser", "Bulk Up", "Quietus Spike", "Rainveil Rejuvenator", "Blessed Wind", "Blitz Automaton", "Boneyard Lurker", "Azorius Keyrune", "Stalking Stones", "Ovinize", "Distorting Lens", "Dream Thrush", "Stave Off", "Act of Treason", "Threads of Disloyalty", "Humility", "Inside Out", "Calming Licid", "Vastwood Animist", "Nightsnare", "Raphael's Technique", "Test of Talents", "Hired Torturer", "Oaken Brawler", "Goblin Archaeologist", "Earth-Cult Elemental", "Ancient Copper Dragon", "Brave the Elements", "Kindred Dominance", "Tribal Unity", "Terraformer", "Astral Cornucopia", "Blood Crypt", "Rustic Clachan", "Palace Siege", "Cave-In", "Massacre", "Blazing Shoal", "Assassin's Blade", "Skyshroud Condor", "Armor of Thorns", "Rout", "Gravecrawler", "Skaab Ruinator", "Scourge of Nel Toth", "Boommobile", "Brave Brawler", "Piercing Rays", "Aether Syphon", "Avishkar Raceway", "Mishra's Workshop", "Future Sight", "Scandalmonger", "Nakaya Shade", "Explore", "Lone Wolf", "Doran, the Siege Tower", "Hightide Hermit", "Fist of Suns", "Crucible of Worlds", "Emergence Zone", "Vedalken Orrery", "Cyclonic Rift", "Damn", "Teleportal", "Fangs of Kalonia", "Unfortunate Accident", "Fire Magic", "Druid Class", "Innkeeper's Talent", "Pixie Guide", "Sister of Silence", "Skyway Robber", "Soldiers of the Watch", "Sworn to the Legion", "Gilanra, Caller of Wirewood", "Valko Indorian", "Primal Plasma"]
        keyed = Map.fromListWith (flip (<>)) (fmap (\card -> (EngineCard.cardKey card, [card])) cards)
        named name = Map.findWithDefault [] (Text.pack name) keyed
    Foldable.for_ wanted $ \name -> do
      Spec.assertBool s (not (Foldable.null (named name))) (name <> ": no such card")
      Spec.assertEqWith s name (fmap (Reading.card Nothing . (\card -> (Card.layout card, fmap printed (Foldable.toList (Card.faces card))))) (named name)) (fmap Right (named name))

  -- Wordings the cards above do not hold, each read one way and worded the same.
  Spec.it s "reads a keyword with its payload" $
    Foldable.for_
      [ "suspend 4\8212{r}",
        "suspend x\8212{x}{w}{w}. x can't be 0.",
        "reinforce x\8212{x}{w}{w}",
        "commander ninjutsu {u}{b}",
        "affinity for artifact creatures",
        "affinity for historic permanents",
        "splice onto instant or sorcery {1}{u}",
        "basic landcycling {1}{g}",
        "emerge from artifact {5}{b}{b}",
        "champion a treefolk or warrior",
        "craft with artifact {1}{u}",
        "craft with two creatures {5}{b}",
        "craft with one or more creatures {5}",
        "craft with one or more {5}",
        "gift a tapped fish",
        "gift an octopus",
        "gift an extra turn",
        "teamwork 3",
        "partner\8212father & son",
        "prototype {2}{r} \8212 3/2",
        "equip planeswalker {1}",
        "equip shaman, warlock, or wizard {1}",
        "equip commander {3}",
        "equip creature token {1}",
        "devour land 3",
        "hexproof from artifacts and enchantments",
        "hexproof from monocolored",
        "protection from everything",
        "protection from mana value 3 or greater"
      ]
      ( \text ->
          Spec.assertEqWith s text (fmap (fmap (fmap Text.toLower . take 1 . Oracle.Keyword.printed Text.empty)) (Ability.keywords (Text.pack text))) [[[Text.pack text]]]
      )

  -- What CR 701 names, in wordings the cards above do not hold, each read one way
  -- and worded the same among others.
  Spec.it s "reads a keyword action" $
    Foldable.for_
      [ "Create a tapped Gold token.",
        "Create two Map tokens.",
        "Investigate three times.",
        "Proliferate twice.",
        "Target creature you control fights target creature you don't control.",
        "Target creature you control explores, then it connives 2.",
        "Support 2.",
        "You may investigate."
      ]
      ( \text -> do
          let read_ = Ability.parse Scope.empty (Text.toLower (Text.pack text))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) Scope.empty) read_) (text <> ": worded otherwise")
      )

  -- Of the ways Oracle text has to say it, the first written is the usual one.
  Spec.it s "words an ability first as most Oracle text does" $
    Foldable.for_
      [ "Target creature gets +2/+2 and gains trample until end of turn.",
        "Creatures you control get +1/+1 until end of turn.",
        "All creatures get -1/-1 until end of turn.",
        "Each opponent loses 1 life and you gain 1 life.",
        "Draw two cards, then discard a card.",
        "Tap target creature. You gain 2 life.",
        "Whenever ~ attacks, it gets +1/+0 until end of turn.",
        "{R}: ~ gets +1/+0 until end of turn.",
        "{T}: Another target creature gets +1/+0 until end of turn.",
        "Creatures you control have flying.",
        "Enchant opponent"
      ]
      ( \text -> do
          let scope = Scope.empty {Scope.permanent = True}
          Spec.assertEqWith s text (Foldable.concatMap (take 1 . Ability.render (Text.pack Reference.self) scope) (Ability.parse scope (Text.toLower (Text.pack text)))) [Text.pack text]
      )

  -- What another wording says better is written only of the text that has it.
  Spec.it s "words an ability as a text wanted does" $
    Foldable.for_
      [ "Target creature gets an additional +2/+2 until end of turn.",
        "Look at the top two cards of your library. Put one of those cards into your hand and the other into your graveyard.",
        "Destroy target nonwhite attacking creature."
      ]
      ( \text -> do
          let read_ = Ability.parse Scope.empty (Text.toLower (Text.pack text))
              worded wanted = Foldable.concatMap (Ability.render (Text.pack Reference.self) Scope.empty {Scope.wanted = wanted}) read_
          Spec.assertBool s (Foldable.elem (Text.pack text) (worded (Just (Text.toLower (Text.pack text))))) (text <> ": not written when wanted")
          Spec.assertBool s (Foldable.notElem (Text.pack text) (worded Nothing)) (text <> ": written unasked")
      )

  -- Where none is, every wording of the words around it is tried with every one of
  -- the ability's.
  Spec.it s "words a quotation as the text aimed at does, whatever closes it" $
    Foldable.for_
      [ "Create a token that's a copy of target creature, except it has \"{T}: You gain 3 life.\"",
        "Create a token that's a copy of target creature, except it has \"{T}: You gain 3 life,\" and it isn't legendary."
      ]
      ( \text -> do
          let lowered = Text.toLower (Text.pack text)
              scope = Scope.empty {Scope.permanent = True}
              read_ = Ability.parse scope lowered
              worded = Ability.wordings id scope {Scope.wanted = Just lowered, Scope.aimed = Just lowered}
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (not (Foldable.any (Foldable.null . worded) read_)) (text <> ": not written when aimed at")
      )

  -- CR 701.41a: a permanent supports others, a spell any.
  Spec.it s "reads support as of other creatures where a permanent says it" $ do
    let filters permanent = do
          Ability.Spell m <- Ability.parse Scope.empty {Scope.permanent = permanent} (Text.pack "support 2.")
          foldMap (fmap TargetSlot.filter . Map.elems . Mode.targetSlots) (Modal.modes m)
    Spec.assertEqWith s "a spell" (filters False) [Nothing]
    Spec.assertEqWith s "a permanent" (filters True) [Just (Filter.Not Filter.IsSource)]

  -- CR 111.10: what "gift a Food" and "gift a Treasure" create (CR 702.174) is
  -- what an instruction to create one does.
  Spec.it s "reads a predefined token as the one a gift creates"
    . Foldable.for_ [("Food", Engine.Keyword.foodToken), ("Treasure", Engine.Keyword.treasureToken)]
    $ \(name, token) -> Spec.assertEqWith s name (lookup (Text.pack name) Predefined.tokens) (Just token)

  -- Events (CR 603.1), in wordings the pool's own cards do not all hold.
  Spec.it s "reads the event a triggered ability waits for" $
    Foldable.for_
      [ "Whenever ~ and at least one other creature attack, you gain 1 life.",
        "Whenever another creature you control attacks alone, it gets +1/+1 until end of turn.",
        "Whenever a Goblin you control attacks one of your opponents, that player loses 1 life.",
        "Whenever a Goblin dealt damage by ~ this turn dies, you gain 1 life.",
        "When ~ enters and whenever you expend 4, draw a card.",
        "Whenever you cast a black spell or a Swamp you control enters, you gain 1 life.",
        "Whenever ~ becomes the target of a spell an opponent controls, draw a card.",
        "Whenever a Goblin you control explores, put a +1/+1 counter on it.",
        "Whenever you commit a crime during your turn, draw a card.",
        "Whenever a creature you control enters during combat, draw a card.",
        "Whenever one or more creature cards are put into your graveyard from your library, you gain 1 life.",
        "Whenever you attack with two or more Goblins, draw that many cards.",
        "Whenever one or more +1/+1 counters are put on another creature you control, you gain that much life.",
        "Whenever you tap a Forest for mana, add an additional {G}.",
        "Whenever a player taps a land for mana, that player adds one mana of any type that land produced.",
        "Whenever you cast or copy a red spell, you gain 1 life.",
        "Whenever an opponent casts a creature spell from exile, you gain 1 life.",
        "Whenever you activate an ability of an artifact that isn't a mana ability, you gain 1 life."
      ]
      (inWording Scope.empty)

  -- What is chosen, in wordings the cards above do not hold.
  Spec.it s "reads what a permanent chooses as it enters" $
    Foldable.for_
      [ "black or red",
        "a color and a creature type",
        "a color and an opponent",
        "a creature type",
        "Island or Swamp",
        "a planeswalker type",
        "a card type",
        "a card type other than creature or land",
        "a card name other than a basic land card name",
        "a noncreature, nonland card name",
        "a nonbasic land card name"
      ]
      ( \text -> do
          let line = Text.pack ("As ~ enters, choose " <> text <> ".")
              read_ = Ability.parse Scope.empty (Text.toLower line)
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem line . Ability.render (Text.pack Reference.self) Scope.empty) read_) (text <> ": worded otherwise")
      )

  -- CR 607.2d: "the chosen ..." is what the source chose as it entered, and is
  -- not read of a source that chose nothing of the kind.
  Spec.it s "reads what a permanent chose, where it chose one" $
    Foldable.for_
      [ (Scope.Color, "{T}: Add two mana of the chosen color."),
        (Scope.Color, "~ is the chosen color in addition to its other colors."),
        (Scope.Color, "Artifact and creature spells of the chosen color can't be cast."),
        (Scope.Subtype SubtypeFamily.CreatureType, "Creature spells you cast of the chosen type cost {1} less to cast."),
        (Scope.Subtype SubtypeFamily.CreatureType, "Creatures you control have protection from creatures of the chosen type."),
        (Scope.Subtype SubtypeFamily.LandType, "Creatures you control have landwalk of the chosen type."),
        (Scope.CardType, "You can't cast spells of the chosen type."),
        (Scope.CardType, "Creatures you control have protection from the chosen card type."),
        (Scope.CardName, "Activated abilities of sources with the chosen name can't be activated."),
        (Scope.CardName, "Players can't cast spells with the chosen name."),
        (Scope.Player, "Whenever the chosen player casts a spell, that player mills a card."),
        (Scope.Player, "At the beginning of the chosen player's draw step, ~ deals 2 damage to that player."),
        (Scope.Player, "Creatures the chosen player controls get -1/-1."),
        (Scope.Player, "When ~ enters, the chosen player loses 2 life.")
      ]
      ( \(choice, text) -> do
          let scope = Scope.empty {Scope.choices = Set.singleton choice}
              read_ among = Ability.parse among (Text.toLower (Text.pack text))
          Spec.assertEqWith s text (Foldable.length (read_ scope)) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) scope) (read_ scope)) (text <> ": worded otherwise")
          Spec.assertEqWith s (text <> " (nothing chosen)") (read_ Scope.empty) []
      )

  -- CR 508.1c, CR 508.1d, CR 509.1b, CR 509.1c: each read one way and worded the
  -- same.
  Spec.it s "reads limits on attacking and blocking" $
    Foldable.for_
      [ "~ can block only creatures with flying.",
        "~ can't block creatures with power 2 or greater.",
        "Cowards can't block Warriors.",
        "~ can't attack or block alone.",
        "~ can't attack alone.",
        "Creatures with flying can't attack you or planeswalkers you control.",
        "Creatures with power 2 or less can't attack you.",
        "~ can't be blocked by more than one creature.",
        "~ can't be blocked except by three or more creatures.",
        "~ can't be blocked except by creatures with flying or reach.",
        "~ can't be blocked by creatures with greater power.",
        "Creatures with power less than ~'s power can't block it.",
        "Creatures with power less than ~'s power can't block creatures you control.",
        "Creatures with flying can't block creatures you control.",
        "~ must be blocked if able.",
        "~ blocks each combat if able.",
        "~ attacks or blocks each combat if able.",
        "All creatures able to block ~ do so.",
        "All Walls able to block ~ do so.",
        "~ can block an additional creature each combat.",
        "~ can block an additional seven creatures each combat.",
        "~ can block any number of creatures.",
        "No more than one creature can attack each combat.",
        "No more than two creatures can attack you each combat.",
        "No more than one creature can block each combat.",
        "Creatures you control can attack as though they didn't have defender.",
        "~ can block creatures with shadow as though it had shadow.",
        "Creatures with islandwalk can be blocked as though they didn't have islandwalk.",
        "~ can't attack unless defending player controls an Island.",
        "~ can't attack if defending player controls an untapped land.",
        "~ can't attack unless you control more creatures than defending player.",
        "~ can't block unless you control more creatures than attacking player.",
        "~ can't attack or block unless you control another creature with power 4 or greater.",
        "~ can't attack unless you've cast a creature spell this turn.",
        "~ can't be blocked as long as defending player controls an artifact.",
        "~ can't be blocked as long as you've drawn two or more cards this turn.",
        "~ can't be blocked as long as it's attacking alone.",
        "As long as ~'s power is 4 or greater, it can attack as though it didn't have defender.",
        "~ can attack as though it didn't have defender as long as there are four or more card types among cards in your graveyard.",
        "During your turn, ~ has hexproof and can't be blocked.",
        "As long as there are seven or more cards in your graveyard, ~ gets +2/+2 and can't block."
      ]
      ( \text -> do
          let scope = Scope.empty {Scope.permanent = True}
              read_ = Ability.parse scope (Text.toLower (Text.pack text))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) scope) read_) (text <> ": worded otherwise")
      )

  -- The gate "unless" names lifts a restriction and the one "as long as" names
  -- imposes it (CR 508.1c), so each is the other's opposite.
  Spec.it s "reads what lifts a restriction apart from what imposes it" $ do
    let gates text = do
          Ability.Static x <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          CombatRestriction.CantAttack a <- RuleAbilities.combatRestrictions (Static.rules x)
          [AffectedUnless.unless a]
        hand comparison k = Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.members Zone.Hand (PlayerRef.Relative PlayerRelation.You) (Filter.And []))) comparison (Quantity.Literal k)))
    Spec.assertEqWith s "unless" (gates "~ can't attack unless you have seven or more cards in hand.") [hand Comparison.AtLeast 7]
    Spec.assertEqWith s "as long as" (gates "~ can't attack as long as you have seven or more cards in hand.") [hand Comparison.AtMost 6]
    Spec.assertEqWith s "if" (gates "~ can't attack if you have seven or more cards in hand.") [hand Comparison.AtMost 6]

  -- Only a rule on attacking or blocking has a defending player (CR 508.5) or an
  -- "unless" to ask about, and whose a creature is is asked of the source's
  -- controller, not the blocker's (CR 109.5).
  Spec.it s "reads no gate or description a sentence has no place for" $
    Foldable.for_
      [ "~ gets +1/+1 as long as defending player controls an Island.",
        "~ gets +1/+1 unless you control an artifact.",
        "Creatures with islandwalk can be blocked as though they didn't have swampwalk.",
        "Creatures with flying can be blocked as though they didn't have flying.",
        "~ can't block creatures you control.",
        "Creatures you control can't be blocked by creatures with greater power.",
        "~ has cascade as long as you control an artifact."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 118.8: each read one way and worded the same.
  Spec.it s "reads an additional cost" $
    Foldable.for_
      [ "sacrifice a creature",
        "sacrifice x lands",
        "sacrifice a creature or enchantment or pay {2}",
        "sacrifice a creature, discard a card, or pay 4 life",
        "discard a card and sacrifice a creature",
        "discard x cards at random",
        "discard a red or green card",
        "exile a creature you control",
        "exile x creature cards from your graveyard",
        "exile two cards from your graveyard or pay {1}{w}",
        "reveal a dragon card from your hand",
        "return x swamps you control to their owner's hand",
        "tap four untapped creatures you control",
        "put a -1/-1 counter on a creature you control",
        "blight 1 or pay {3}",
        "behold a merfolk and exile it",
        "forage or pay {b}",
        "waterbend {x}",
        "you may waterbend {6}",
        "you may collect evidence 6",
        "you may pay {2}{r}",
        "you may pay {1}{g} any number of times"
      ]
      ( \text -> do
          let line = Text.pack ("as an additional cost to cast ~, " <> text <> ".")
              read_ = Ability.parse Scope.empty line
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertEqWith s text (fmap (fmap Text.toLower . take 1 . Ability.render (Text.pack Reference.self) Scope.empty) read_) [[line]]
      )

  -- CR 118.9, CR 601.3: each read one way and worded the same.
  Spec.it s "reads when, whence and for what a spell may be cast" $
    Foldable.for_
      [ "You may pay {1} and return a basic land you control to its owner's hand rather than pay ~'s mana cost.",
        "You may pay {B} rather than pay ~'s mana cost if there are thirteen or more creatures on the battlefield.",
        "If it's not your turn, you may exile a red card from your hand rather than pay ~'s mana cost.",
        "If an opponent controls an Island and you control a Forest, you may cast ~ without paying its mana cost.",
        "If three or more creatures are attacking, you may pay {U} rather than pay ~'s mana cost.",
        "You may exile a red card with mana value X from your hand rather than pay ~'s mana cost.",
        "Cast ~ only during the declare attackers step and only if you've been attacked this step.",
        "Cast ~ only during combat on your turn before blockers are declared.",
        "Cast ~ only during an opponent's turn, before attackers are declared.",
        "Cast ~ only if you control two or more Vampires.",
        "Cast ~ only if a creature is attacking you.",
        "You may cast ~ from your graveyard by paying 3 life and discarding a card in addition to paying its other costs.",
        "You may cast ~ from your graveyard by paying {3}{R} and exiling four other cards from your graveyard rather than paying its mana cost.",
        "You may cast ~ from your graveyard using its blitz ability.",
        "You may cast ~ from your graveyard as long as you control a Zombie.",
        "You may cast ~ from your graveyard. If you do, it enters with a finality counter on it.",
        "You may cast ~ from exile.",
        "You may cast ~ as though it had flash if you pay {2} more to cast it.",
        "You may cast ~ as though it had flash if you control a Faerie.",
        "If you control a creature with power 4 or greater, you may cast ~ as though it had flash.",
        "You may cast ~ as though it had flash by tapping three untapped creatures you control with flying in addition to paying its other costs.",
        "You may cast ~ as though it had flash if you behold a Dragon as an additional cost to cast it."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.announced = True})

  -- CR 604.1, CR 611.2a, CR 608.2g.
  Spec.it s "reads what players may cast, play and activate" $
    Foldable.for_
      [ "You may cast Spider spells and noncreature spells from the top of your library.",
        "You may play lands and cast creature spells from the top of your library.",
        "As long as you control a creature, you may play lands from the top of your library.",
        "You may look at the top card of your library any time, and you may play lands and cast spells from the top of your library.",
        "Once during each of your turns, you may cast an artifact spell from your graveyard.",
        "Once each turn, you may play a land from your graveyard.",
        "During your turn, you may play cards exiled with ~.",
        "You may cast spells from among cards exiled with ~.",
        "Any player may cast creature and enchantment spells as though they had flash.",
        "Each player may play an additional land on each of their turns.",
        "You may cast spells from your hand without paying their mana costs.",
        "You may play two additional lands this turn.",
        "You may cast creature spells this turn as though they had flash.",
        "Until end of turn, you may play lands and cast spells from your graveyard.",
        "You may cast a noncreature spell with mana value 4 or less from your hand without paying its mana cost.",
        "You may cast target instant or sorcery card from your graveyard without paying its mana cost. If that spell would be put into your graveyard, exile it instead.",
        "You may cast target instant card from an opponent's graveyard.",
        "{R}, {T}: You may play the exiled card without paying its mana cost.",
        "Whenever ~ attacks, you may cast the exiled card without paying its mana cost.",
        "{2}: ~ gets +1/+1 until end of turn. Any player may activate this ability but only during any upkeep step.",
        "{2}: ~ gets +1/+1 until end of turn. Only your opponents may activate this ability and only as a sorcery.",
        "{5}, {T}: Draw a card. This ability costs {1} less to activate for each artifact you control. Activate only once each turn.",
        "{1}, {T}: Tap target creature. This ability costs {1} less to activate during your turn.",
        "{2}, {T}: Tap target creature. This ability costs {1} less to activate if it targets a creature with power 3 or less.",
        "Equip {4}. This ability costs {3} less to activate if you're the monarch.",
        "When you cast ~, any player may sacrifice a creature of their choice. If a player does, counter ~.",
        "Whenever ~ attacks, draw a card unless any player pays {2}.",
        "Whenever a land you control enters, ~ can attack this turn as though it didn't have defender.",
        "Whenever ~ attacks, it assigns no combat damage this turn.",
        "Boast \8212 {1}, Sacrifice a creature: Draw a card.",
        "Max speed \8212 ~ gets +1/+1 and has menace.",
        "Max speed \8212 You may play lands and cast spells from the top of your library."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  -- CR 106.6.
  Spec.it s "reads what mana may be spent on" $
    Foldable.for_
      [ "Spend this mana only to cast a Dragon creature spell.",
        "Spend this mana only to cast artifact spells or activate abilities of artifacts.",
        "Spend this mana only to cast an artifact spell or activate an ability of an artifact source.",
        "Spend this mana only to cast spells from exile.",
        "Spend this mana only to cast kicked spells.",
        "Spend this mana only to activate abilities.",
        "Spend this mana only on costs that contain {X}.",
        "This mana can't be spent to cast nonartifact spells.",
        "This mana can't be spent to cast spells from your hand."
      ]
      (inWording Scope.empty {Scope.permanent = True} . ("{T}: Add {C}{C}. " <>))

  Spec.it s "reads no permission, price or restriction out of place" $
    Foldable.for_
      [ -- {0} beside another cost says nothing.
        "You may pay {0} and sacrifice a creature rather than pay ~'s mana cost.",
        "{T}: Draw a card. Spend this mana only to cast creature spells.",
        "Add {C}. Spend this mana only to cast creature spells. Spend this mana only to cast artifact spells.",
        -- The cost would be the lower one.
        "{2}: Draw a card. This ability costs {1} less to activate.",
        "Trample. This ability costs {1} less to activate during your turn.",
        "Boast \8212 Flying",
        "Boast \8212 When ~ enters, draw a card.",
        "You may cast ~ from your hand."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))) [])

  -- A land's "or" is a mode for each kind of mana. A loyalty ability is no mana
  -- ability (CR 605.1a), so its kind is chosen as it resolves.
  Spec.it s "reads the mana of a loyalty ability as chosen when it resolves" $ do
    let modes text = do
          Ability.Activated a <- Ability.parse Scope.empty (Text.pack text)
          pure (Foldable.length (Modal.modes (ActivatedAbility.modal a)))
    Spec.assertEqWith s "a land" (modes "{t}: add {r} or {g}.") [2]
    Spec.assertEqWith s "a planeswalker" (modes "[+1]: add {r} or {g}.") [1]

  -- Two prices would be of one name.
  Spec.it s "reads no card with two abilities that change their own cost" $ do
    let priced :: Integer -> String
        priced n = "{" <> show n <> "}: Draw a card. This ability costs {1} less to activate for each artifact you control."
        reading ls = Reading.card Nothing (Layout.Normal, [(Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack (unlines ls))) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.fromList [CardType.Artifact]) []) Nothing Nothing Map.empty, Nothing, Nothing)])
    Spec.assertBool s (Either.isRight (reading [priced 4])) "one is read"
    Spec.assertEqWith s "two" (either Foldable.toList (const []) (reading [priced 4, priced 5])) [Text.pack "text: an ability a card of its types does not have"]

  -- CR 118.8b: "you may" is once at most, however card data writes it, and "any
  -- number of times" is no such cost.
  Spec.it s "reads an additional cost you may pay as paid once at most" $ do
    let costs lax text = do
          Ability.Additional c <- Ability.parse Scope.empty {Scope.lax = lax} (Text.pack ("as an additional cost to cast ~, you may " <> text <> "."))
          case c of
            Cost.Optional o -> [Just (OptionalCost.limit o)]
            _ -> [Nothing]
    Spec.assertEqWith s "a choice" (costs False "behold a dragon") [Nothing]
    Spec.assertEqWith s "a choice in either order, or a count" (costs True "behold a dragon") [Nothing, Nothing, Just (Just 1)]
    Spec.assertEqWith s "mana" (costs True "pay {2}{r}") [Just (Just 1)]
    Spec.assertEqWith s "any number of times" (costs True "pay {1}{g} any number of times") [Just Nothing]

  -- CR 601.2f, CR 602.2b: each read one way and worded the same.
  Spec.it s "reads what a cost comes to" $ do
    Foldable.for_
      [ "~ costs {1}{W} more to cast for each target beyond the first.",
        "~ costs {3} less to cast if it targets a tapped creature.",
        "~ costs {2} less to cast if it targets a blue spell.",
        "~ costs {2} more to cast if it targets a Dragon.",
        "~ costs {1} less to cast for each creature in your party.",
        "~ costs {1} less to cast for each instant and sorcery card in your graveyard.",
        "~ costs {1} less to cast for each basic land type among lands you control.",
        "~ costs {1} less to cast for each color among permanents you control.",
        "~ costs {1} less to cast for each creature that died this turn.",
        "~ costs {1} less to cast for each card you've drawn this turn.",
        "~ costs {X} less to cast, where X is the greatest power among creatures you control.",
        "~ costs {X} less to cast, where X is the total mana value of Dragons you control.",
        "~ costs {X} less to cast, where X is the number of differently named lands you control.",
        "~ costs {X} less to cast, where X is your devotion to black.",
        "~ costs {2} less to cast if you control a Wizard.",
        "~ costs {2} less to cast if a creature died this turn.",
        "~ costs {2} less to cast if you've cast another spell this turn.",
        "~ costs {2} less to cast if you've cast another instant or sorcery spell this turn.",
        "~ costs {2} less to cast if it's bargained.",
        "~ costs {4} less to cast if a creature is attacking you.",
        "~ costs {2} less to cast if you've gained 3 or more life this turn.",
        "~ costs {2} less to cast if you attacked this turn.",
        "~ costs {2} less to cast if you've committed a crime this turn.",
        "~ costs {2} less to cast if you've sacrificed an artifact this turn.",
        "~ costs {2} less to cast if it's night.",
        "~ costs {2} less to cast during your turn.",
        "During turns other than yours, ~ costs {2} more to cast.",
        "If you have 3 or less life, ~ costs {6} less to cast."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ "Spells your opponents cast that target ~ cost {2} more to cast.",
        "Spells you cast that target a creature cost {2} less to cast.",
        "The first creature spell you cast each turn costs {2} less to cast.",
        "The second spell you cast each turn costs {1} less to cast.",
        "The first spell you cast during each of your turns that targets a creature costs {1} less to cast.",
        "The first noncreature spell each opponent casts each turn costs {1} more to cast.",
        "Kithkin spells and Soldier spells you cast cost {1} less to cast.",
        "Red creature spells and green creature spells cost {1} more to cast.",
        "Aura and Equipment spells you cast cost {X} less to cast, where X is ~'s power.",
        "Creature spells you cast with power 4 or greater cost {2} less to cast.",
        "Creature spells with flying you cast cost {1} less to cast.",
        "Colorless spells you cast with mana value 7 or greater cost {1} less to cast.",
        "Face-down creature spells you cast cost {1} less to cast.",
        "Spells you cast from your graveyard cost {1} less to cast.",
        "Spells you cast from anywhere other than your hand cost {2} less to cast.",
        "Creature spells you cast cost {1} less to cast for each +1/+1 counter on ~.",
        "Cleric spells you cast cost {W}{B} less to cast. This effect reduces only the amount of colored mana you pay.",
        "During your turn, spells you cast cost {1} less to cast for each creature you control with power 4 or greater.",
        "Spells your opponents cast during your turn cost {1} more to cast.",
        "Noncreature spells you cast cost {1} less to cast as long as there are three or more Lesson cards in your graveyard.",
        "As long as ~ is tapped, creature spells you cast cost {2} less to cast.",
        "Equip abilities you activate that target ~ cost {3} less to activate.",
        "Activated abilities of creatures you control cost {2} less to activate. This effect can't reduce the mana in that cost to less than one mana.",
        "Activated abilities cost {2} more to activate unless they're mana abilities.",
        "Abilities you activate that aren't mana abilities cost {2} less to activate. This effect can't reduce the mana in that cost to less than one mana."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  -- CR 701.27f, CR 709.5h, CR 712.11a, CR 723.3a: what faces of the layouts of
  -- more than one say, in wordings the cards above do not hold.
  Spec.it s "reads what only a card of more than one face says" $
    Foldable.for_
      [ "When ~ transforms into ~, draw a card.",
        "Whenever ~ enters or transforms into ~, draw a card.",
        "When you unlock this door, ~ deals 4 damage to target creature an opponent controls.",
        "When ~ dies, return it to the battlefield tapped and transformed under its owner's control.",
        "When ~ dies, return it to the battlefield converted under its owner's control.",
        "Whenever ~ attacks, you may exile ~, then return it to the battlefield transformed under your control.",
        "Whenever ~ deals combat damage to a player, convert it.",
        "Whenever ~ attacks, it becomes prepared.",
        "If ~ would be put into a graveyard from anywhere, exile it instead.",
        "At the beginning of each upkeep, if no spells were cast last turn, transform ~.",
        "At the beginning of each upkeep, if a player cast two or more spells last turn, transform ~.",
        "At the beginning of the end step, if there are two or more ki counters on ~, you may flip it.",
        "~ gets +1/+1 as long as there are three or more charge counters on ~.",
        "Whenever ~ becomes blocked by a creature, the blocking creature gets -1/-1 until end of turn.",
        "As ~ enters, you may pay 3 life. If you don't, it enters tapped.",
        "As ~ enters, you may reveal an Island or Swamp card from your hand. If you don't, ~ enters tapped.",
        "At the beginning of your upkeep, you may sacrifice an artifact. If you don't, tap ~.",
        "Whenever ~ attacks, it deals 1 damage to each of up to one target creature, up to one target player, and/or up to one target planeswalker."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)})

  Spec.it s "reads no cost change that says too little" $
    Foldable.for_
      [ -- The mana cost would say it.
        "~ costs {2} less to cast.",
        "~ costs {X} less to cast.",
        "~ costs {2} less to cast if it's kicked.",
        "Spells you cast cost {X} less to cast.",
        "Spells you cast cost {2} more to cast. This effect can't reduce the mana in that cost to less than one mana.",
        -- A permanent has an "another", and a spell not yet cast has none.
        "~ costs {2} less to cast if you control another Wizard."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- "Target beyond the first" counts the targets the spell's instructions
  -- choose, by whatever name card data gives them (CR 601.2c).
  Spec.it s "reads a cost for targets as of those the spell chooses" $ do
    let sorcery text = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Sorcery) []) Nothing Nothing Map.empty
        costs text = fmap (Foldable.concatMap (\f -> fmap Pricing.counted (CastingCosts.costReductions (Face.castingCosts f)) <> fmap Just (Foldable.concatMap (Map.keys . Mode.targetSlots) (Modal.modes (Face.spell f)))) . Card.faces) (Reading.card Nothing (Layout.Normal, [(sorcery text, Nothing, Nothing)]))
        refused = Left (NonEmpty.singleton (Text.pack "text: a cost for targets the spell does not choose"))
        slot = Just (SlotName.MkSlotName (Text.pack "target"))
    Spec.assertEqWith s "one slot" (costs "This spell costs {1} more to cast for each target beyond the first.\nDestroy any number of target creatures.") (Right [slot, slot])
    Spec.assertEqWith s "none" (costs "This spell costs {1} more to cast for each target beyond the first.\nDraw a card.") refused

  -- CR 702.165a: what is printed above a backup line it does not grant.
  Spec.it s "reads a backup ability with the keywords above it" $ do
    let above text = Scope.above (Oracle.scopeOf (Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty))
    Spec.assertEqWith s "flash above, hexproof below" (above "Flash\nBackup 1 (When this creature enters, ...)\nHexproof") (Set.singleton Keyword.Flash)
    Spec.assertEqWith s "nothing above" (above "Backup 1\nHexproof") Set.empty
    Spec.assertEqWith s "no backup" (above "Flash\nHexproof") Set.empty

  -- CR 603.12: an ability a payment creates, worded after it.
  Spec.it s "reads an ability triggered when you pay" $ do
    Foldable.for_
      [ "When ~ enters, you may pay {2}. When you do, ~ deals 3 damage to any target.",
        "When ~ enters, you may sacrifice an artifact. When you do, target opponent discards two cards.",
        "Whenever ~ attacks, you may discard a card. When you do, return target creature card from your graveyard to your hand.",
        "Whenever ~ attacks, you may pay {1}{R}. When you do, choose one \8212 \8226 ~ deals 2 damage to target creature. \8226 Target player discards a card."
      ]
      (inWording Scope.empty)
    -- The creature sacrificed, not the one that attacked or any targeted.
    let read_ = Ability.parse Scope.empty . Text.pack
        said whose = read_ ("whenever a creature you control attacks, you may sacrifice another creature. when you do, you gain x life, where x is " <> whose <> " power.")
    Spec.assertEqWith s "the creature sacrificed is read" (Foldable.length (said "the sacrificed creature's")) 1
    Spec.assertEqWith s "that creature is the one sacrificed" (said "that creature's") (said "the sacrificed creature's")
    -- What it targets is chosen as it is put on the stack, not before (CR 603.3d).
    let targeted = do
          Ability.Triggered t <- read_ "when ~ enters, you may pay {2}. when you do, destroy target creature."
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          [Map.keys (Mode.targetSlots m)]
    Spec.assertEqWith s "the ability paid for has no target" targeted [[]]
    Spec.assertEqWith s "nothing after the ability" (read_ "when ~ enters, you may pay {2}. when you do, draw a card") []

  -- Two such abilities of one card need two names, and inlining them undoes it.
  Spec.it s "names each ability triggered when you pay apart" $ do
    let text = Text.pack "When X enters, you may pay {2}. When you do, draw a card.\nWhen X dies, you may pay {2}. When you do, you gain 2 life."
        face = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just text) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty
        number = Just (Text.pack "1")
    case Reading.card Nothing (Layout.Normal, [(face, number, number)]) of
      Left why -> Spec.assertBool s False (show why)
      Right card -> do
        let made = Foldable.toList (Card.faces card)
        Spec.assertEqWith s "the names" (fmap (fmap (Text.unpack . AbilityName.unwrap) . Map.keys . Face.delayedAbilities) made) [["when you do", "when you do 2"]]
        Spec.assertEqWith s "what each says" (Foldable.concatMap (\f -> misread (Oracle.scopeOf f) (Reflexive.inlinedFace f) (Oracle.readings f)) made) []

  -- CR 603.7: likewise those that trigger later, which are named apart from them.
  Spec.it s "names each ability that triggers later apart" $ do
    let text = Text.pack "When X enters, exile another target creature. Return that card to the battlefield under its owner's control at the beginning of the next end step.\nWhen X dies, draw a card at the beginning of the next turn's upkeep."
        face = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just text) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty
        number = Just (Text.pack "1")
    case Reading.card Nothing (Layout.Normal, [(face, number, number)]) of
      Left why -> Spec.assertBool s False (show why)
      Right card -> do
        let made = Foldable.toList (Card.faces card)
        Spec.assertEqWith s "the names" (fmap (fmap (Text.unpack . AbilityName.unwrap) . Map.keys . Face.delayedAbilities) made) [["later", "later 2"]]
        Spec.assertEqWith s "what each says" (Foldable.concatMap (\f -> misread (Oracle.scopeOf f) (Reflexive.inlinedFace f) (Oracle.readings f)) made) []

  -- CR 701.20e: the cards looked at, those taken and those left.
  Spec.it s "reads what is done with cards looked at" $
    Foldable.for_
      [ "Look at the top two cards of your library. Put one of them into your hand and the other on the bottom of your library.",
        "Look at the top four cards of your library. Put one of them into your hand and the rest into your graveyard.",
        "Look at the top four cards of your library. Put two of them into your hand and the rest on the bottom of your library in a random order.",
        "Look at the top three cards of your library, then put one of them into your hand and the rest on the bottom of your library in any order.",
        "Look at the top three cards of your library. Put one of them into your hand, one of them into your graveyard, and the other on the bottom of your library.",
        "Look at the top five cards of your library. Put up to two land cards from among them onto the battlefield tapped and the rest on the bottom of your library in a random order.",
        "Look at the top five cards of your library. You may reveal any number of land cards from among them and put them into your hand. Put the rest on the bottom of your library in a random order.",
        "Look at the top four cards of your library. You may reveal up to two instant or sorcery cards from among them and put them into your hand. Put the rest into your graveyard.",
        "Look at the top X cards of your library. Put one of them into your hand and the rest on the bottom of your library in any order.",
        "Look at the top ten cards of your library, then exile any number of them and put the rest back in any order.",
        "Look at the top five cards of target opponent's library. Put one of them into their graveyard and the rest on top of their library in any order.",
        "Look at the top card of your library. If it's a creature card, you may reveal it and put it into your hand."
      ]
      (inWording Scope.empty)

  -- "It" is the card sought, in the hand, and not the one that died.
  Spec.it s "puts a card sought as another dies onto the battlefield from wherever it is" $ do
    let moves = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack "when ~ dies, seek a creature card and put it onto the battlefield.")
          Effect.MoveToZone m <- foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
          pure (MoveToZone.zone m, MoveToZone.origin m)
    Spec.assertEqWith s "sought, then put" moves [(Zone.Hand, Nothing), (Zone.Battlefield, Nothing)]

  -- The current wording is the first, and the card reference prints it.
  Spec.it s "returns no card from a library to a hand" $
    Foldable.for_
      [ "Look at the top card of your library. You may put that card into your hand.",
        "Look at the top card of your library. Put it into your hand."
      ]
      ( \text -> do
          let read_ = Ability.parse Scope.empty (Text.toLower (Text.pack text))
              current = foldMap (take 1 . Ability.render (Text.pack Reference.self) Scope.empty) read_
          Spec.assertEqWith s (text <> ": one wording") (Foldable.length current) 1
          Spec.assertBool s (not (Foldable.any (Text.isInfixOf (Text.pack "eturn")) current)) (show current)
      )

  Spec.it s "reads nothing of cards that were not looked at" $
    Foldable.for_
      [ "Put one of them into your hand.",
        "Put them back in any order.",
        "Look at target player's hand. Put one of them into your hand.",
        -- Nothing is left where nothing was taken, nor taken where nothing is left.
        "Look at the top four cards of your library. Put the rest into your graveyard.",
        "Look at the top two cards of your library. Put one of them into your hand and the other on the bottom of your library. Put the rest into your graveyard.",
        -- One card has no rest, and of several none is "it".
        "Look at the top card of your library. Put the rest into your graveyard.",
        "Look at the top two cards of your library. If it's a land card, you gain 2 life.",
        -- A card is no creature (CR 109.2).
        "Look at the top card of your library. Destroy that creature.",
        -- Whose library it is.
        "Look at the top four cards of target opponent's library. Put one of them into your hand and the rest into your graveyard."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 400.7, CR 110.2a: a card moved, by whom it is chosen and under whose control
  -- it enters.
  Spec.it s "reads cards moved out of graveyards and hands" $ do
    Foldable.for_
      [ "Return target creature card from your graveyard to the battlefield tapped.",
        "Return target creature card from your graveyard to the battlefield with a finality counter on it.",
        "Return target creature card with mana value 2 or less from your graveyard to the battlefield.",
        "Return up to two target creature cards from your graveyard to the battlefield.",
        "Return any number of target creature cards with total mana value 6 or less from your graveyard to the battlefield.",
        "Return target creature card from your graveyard to the battlefield. It gains haste until end of turn.",
        "Return all creature cards from your graveyard to the battlefield.",
        "Return all land cards from your graveyard to your hand.",
        "Return a creature card from your graveyard to your hand.",
        "Return a creature card at random from your graveyard to your hand.",
        "Mill three cards, then you may return a land card from your graveyard to your hand.",
        "Exile target creature card from a graveyard that was put there from the battlefield this turn.",
        "Put target creature card from a graveyard onto the battlefield under your control.",
        "Put target creature card from a graveyard onto the battlefield tapped under its owner's control.",
        "Put target card from a graveyard on the bottom of its owner's library.",
        "Return target creature card from a graveyard to its owner's hand.",
        "You may put a land card from your hand onto the battlefield tapped.",
        "You may put up to two land cards from your hand onto the battlefield.",
        "Exile target player's graveyard.",
        "Exile each opponent's graveyard.",
        "Exile all graveyards.",
        "Exile all creature cards from all graveyards.",
        "Target player exiles a card from their graveyard.",
        "Each player returns all creature cards from their graveyard to the battlefield.",
        "Target player shuffles their graveyard into their library.",
        "Each player shuffles their hand and graveyard into their library, then draws seven cards.",
        "Target player shuffles up to four target cards from their graveyard into their library.",
        "Shuffle any number of target creature cards from your graveyard into your library.",
        "Draw cards equal to the number of creature cards in all graveyards."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ "Whenever ~ attacks, return target creature card with mana value less than or equal to ~'s power from your graveyard to the battlefield.",
        "Whenever ~ attacks, return target creature card with mana value X or less from your graveyard to the battlefield, where X is the number of lands you control.",
        "Whenever ~ or another creature you control dies, return target creature card with lesser mana value from your graveyard to the battlefield.",
        "Whenever ~ attacks, exile target creature card with lesser power from your graveyard.",
        "When ~ dies, return it to the battlefield tapped under its owner's control.",
        "When ~ dies, shuffle it into its owner's library.",
        "{2}: Return ~ from your graveyard to the battlefield tapped.",
        "Whenever a Ninja you control enters, you may return ~ from your graveyard to the battlefield attached to that creature.",
        "Whenever ~ deals combat damage to a player, you may put target creature card from that player's graveyard onto the battlefield under your control.",
        "Whenever ~ attacks, return target creature card from your graveyard to the battlefield tapped and attacking."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)})

  -- CR 601.2c, CR 601.2d.
  Spec.it s "reads several targets at once" $ do
    Foldable.for_
      [ "Any number of target players each draw a card.",
        "Up to two target opponents each lose 2 life.",
        "Up to one target player discards a card.",
        "Destroy target creature and target land.",
        "Destroy up to one target artifact, up to one target creature, and up to one target land.",
        "Return target permanent you control and target permanent you don't control to their owners' hands.",
        "Distribute three +1/+1 counters among one, two, or three target creatures.",
        "~ deals 2 damage to target creature and 1 damage to any other target.",
        "For each opponent, tap up to one target creature that player controls.",
        "Tap up to X target creatures, where X is the number of Islands you control.",
        "Untap up to two lands.",
        "Tap all creatures target player controls."
      ]
      (inWording Scope.empty)
    -- CR 601.2b: an X the spell or ability announces.
    Foldable.for_
      [ "Tap X target creatures.",
        "Tap up to X target creatures.",
        "Destroy target creature with mana value X or less.",
        "Destroy target creature with power X or greater.",
        "Destroy each creature with mana value X or less.",
        "Put a +1/+1 counter on each of X target creatures.",
        "Return X target creature cards from your graveyard to your hand.",
        "Search your library for a creature card with mana value X or less, put it onto the battlefield, then shuffle."
      ]
      (inWording Scope.empty {Scope.known = Scope.Announced})
    -- CR 508.5: of the source, or of the creature the event was about.
    Foldable.for_
      [ "Whenever ~ attacks, tap target creature defending player controls.",
        "Whenever a creature you control attacks, tap target creature defending player controls."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  -- CR 601.2c: how many targets there are and what they may be is settled before
  -- anything is paid, or moved, as the ability resolves.
  Spec.it s "reads no target or card the words do not settle" $
    Foldable.for_
      [ -- No X was announced, and one paid later chooses no target.
        "Tap X target creatures.",
        "Destroy target creature with mana value X or less.",
        "You may pay {X}. If you do, tap X target creatures.",
        -- Nothing has left.
        "Return it to the battlefield.",
        -- Nothing is announced for each of them.
        "For each opponent, proliferate."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 400.7j: "it" after a move is the object the card became.
  Spec.it s "reads a card put onto the battlefield as what it became" $ do
    let changed text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          effects <- fmap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Foldable.toList (Modal.modes m))
          let slots = foldMap (\e -> case e of Effect.MoveToZone x -> foldMap pure (MoveToZone.slot x); _ -> []) effects
              refs = foldMap (\e -> case e of Effect.ModifyTarget x -> [ModifyTarget.ref x]; _ -> []) effects
          [(slots, refs)]
        returned = SlotName.MkSlotName (Text.pack "returned")
    Spec.assertEqWith s "named after" (changed "Return target creature card from your graveyard to the battlefield. It gains haste until end of turn.") [([returned], [ObjectRef.InSlot returned])]
    Spec.assertEqWith s "not named" (changed "Return target creature card from your graveyard to the battlefield. Draw a card.") [([], [])]
    -- By Sister Hospitaller's ruling, as it last existed in the graveyard.
    let counted = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack "return target creature card from your graveyard to the battlefield. you gain life equal to its toughness.")
          Effect.GainLife q <- foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
          [PlayerQuantity.quantity q]
    Spec.assertEqWith s "its toughness" counted [Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (SlotName.MkSlotName (Text.pack "target")) (Quantity.Measure Measure.Toughness))]

  -- CR 607.2h: each "when you do" is linked to the exert in its own paragraph.
  Spec.it s "names each exert paragraph apart" $ do
    let text = Text.pack "You may exert X as it attacks. When you do, draw a card.\nYou may exert X as it attacks. When you do, you gain 2 life."
        face = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just text) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty
        number = Just (Text.pack "1")
    case Reading.card Nothing (Layout.Normal, [(face, number, number)]) of
      Left why -> Spec.assertBool s False (show why)
      Right card -> do
        let made = Foldable.toList (Card.faces card)
            named n = Just (AbilityName.MkAbilityName (Text.pack n))
            offered f = do
              (Keyword.Exert exert, count) <- Map.toList (Face.keywords f)
              [(Exert.linked exert, count)]
            watched f = do
              TriggerCondition.PermanentActs acts <- fmap TriggeredAbility.condition (Face.triggeredAbilities f)
              [PermanentActed.linked (PermanentActsTrigger.acted acts)]
        Spec.assertEqWith s "the offers" (fmap offered made) [[(named "when you do", 1), (named "when you do 2", 1)]]
        Spec.assertEqWith s "the triggers" (fmap watched made) [[named "when you do", named "when you do 2"]]
        Spec.assertEqWith s "what each says" (Foldable.concatMap (\f -> misread (Oracle.scopeOf f) (Reflexive.inlinedFace f) (Oracle.readings f)) made) []
        Spec.assertEqWith s "and renders" (Oracle.render card) (Just text)

  -- CR 702.159a, CR 711.2, CR 715.2, CR 717.2, CR 720.3, CR 722.2.
  Spec.it s "reads what a symbol qualifies" $ do
    Foldable.for_
      [ "LEVEL 2-6\n3/3\nFirst strike",
        "LEVEL 7+\n4/4\nFlying, trample\n{R}: ~ gets +1/+0 until end of turn.",
        "LEVEL 1-4\n4/2",
        "LEVEL 1-7\n{T}: Add {W}.",
        "LEVEL 3+\n5/5\n~ can't be blocked except by black creatures.",
        "3+ | Flying, haste",
        "8+ | Flying\nWhenever ~ attacks, draw a card.\nOther artifacts you control have hexproof and indestructible.",
        "3+ | You may play an additional land on each of your turns.",
        "{2}{R}: Level 2\nWhenever you discard a card, draw a card.",
        "{3}{W}: Level 3\nWhen ~ becomes level 3, draw a card.",
        "To solve \8212 You control seven or more lands.",
        "Solved \8212 {1}{B}, Sacrifice ~: Draw a card. Activate only as a sorcery.",
        "Solved \8212 Whenever you cast an instant or sorcery spell, draw a card.",
        "Solved \8212 Creatures you control get +1/+0.",
        "I \8212 Draw a card.",
        "Visit \8212 Creatures you control get +1/+0 until end of turn.",
        "II, III \8212 Knights you control get +2/+1 until end of turn."
      ]
      (inWording Scope.empty)
    -- The abilities a section comes to, by where the gate is.
    let gates text = do
          a <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          x <- spread a
          case x of
            Ability.Static y -> fmap StaticAbility.condition (Static.changes y)
            Ability.Triggered t -> [TriggeredAbility.intervening t]
            Ability.Rule r -> [PlayerStaticAbility.condition r]
            _ -> []
        level comparison n = Condition.Compares (Compares.MkCompares (Quantity.ObjectCounters CounterKind.Level) comparison (Quantity.Literal n))
        solved comparison n = Condition.Compares (Compares.MkCompares (Quantity.HasDesignation Designation.Solved) comparison (Quantity.Literal n))
        yours = Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 1))
    Spec.assertEqWith s "between two levels" (gates "LEVEL 2-6\n3/3") [Just (Condition.All [level Comparison.AtLeast 2, level Comparison.AtMost 6])]
    Spec.assertEqWith s "from a level" (gates "LEVEL 7+\n4/4\nOther creatures you control get +1/+1.") [Just (level Comparison.AtLeast 7), Just (level Comparison.AtLeast 7)]
    Spec.assertEqWith s "a condition of its own" (gates "Solved \8212 During your turn, ~ has flying.") [Just (Condition.All [solved Comparison.AtLeast 1, yours])]
    Spec.assertEqWith s "what is solved" (gates "Solved \8212 At the beginning of your upkeep, draw a card.") [Just (solved Comparison.AtLeast 1)]
    Spec.assertEqWith s "chapters" (Foldable.length (gates "I, II \8212 Draw a card.")) 2

  Spec.it s "reads no symbol with nothing it could qualify" $
    Foldable.for_
      [ "3+ | ",
        "{1}{R}: Level 2",
        "Solved \8212 Enchant creature",
        "I \8212 Flying",
        "To solve \8212 Draw a card."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 722.2b: the box is beside the symbol the reminder text names, or else the
  -- last.
  Spec.it s "finds the station symbol a box is beside" $ do
    let at = Section.creatureAt . Text.pack
    Spec.assertEqWith s "named" (at "Station (It's an artifact creature at 4+.)\n4+ | Flying\n8+ | Draw") (Just 4)
    Spec.assertEqWith s "the last" (at "Station\n3+ | Flying\n12+ | Haste") (Just 12)
    Spec.assertEqWith s "none" (at "Flying") Nothing

  -- CR 606.4, CR 114.2, CR 903.3a.
  Spec.it s "reads what a planeswalker says" $
    Foldable.for_
      [ "[+1]: Draw a card.",
        "[0]: You gain 2 life.",
        "[\8722\&3]: Destroy target creature.",
        "[\8722X]: ~ deals X damage to target creature.",
        "[\8722\&8]: ~ deals 10 damage to target player or planeswalker and each creature that player or that planeswalker's controller controls.",
        "[\8722\&6]: You get an emblem with \"Creatures you control get +1/+1 and have flying.\"",
        "[\8722\&6]: You get an emblem with \"Swamps you control have '{T}: Add {B}{B}.'\"",
        "[\8722\&7]: Target opponent gets an emblem with \"At the beginning of your upkeep, this emblem deals 1 damage to you.\"",
        "[\8722\&9]: You get an emblem with \"Creatures you control have haste\" and \"You have no maximum hand size.\"",
        "~ can be your commander.",
        "~ is banned."
      ]
      ( \text -> do
          let scope = Scope.empty {Scope.permanent = True}
              read_ = Ability.parse scope (Normalise.nounReferences (Text.toLower (Text.pack text)))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) scope) read_) (text <> ": worded otherwise")
      )

  -- A second sentence's X is the first's, not one announced (CR 107.3i).
  Spec.it s "reads an X a sentence before has said the value of" $ do
    let scope = Scope.empty {Scope.permanent = True}
        read_ = Ability.parse scope . Text.pack
    inWording scope "[+2]: ~ deals X damage to each opponent, where X is the number of artifacts you control. You gain X life."
    Spec.assertEqWith
      s
      "the first's"
      (read_ "[+2]: ~ deals x damage to each opponent, where x is the number of artifacts you control. you gain x life.")
      (read_ "[+2]: ~ deals x damage to each opponent and you gain x life, where x is the number of artifacts you control.")
    Spec.assertEqWith s "a third's" (read_ "[+2]: ~ deals x damage to each opponent, where x is the number of artifacts you control. you gain x life. you lose x life.") []

  -- "That much" and "that many" are the amount of the event.
  Spec.it s "reads the amount of an event" $
    Foldable.for_
      [ "Whenever ~ is dealt damage, it deals that much damage to any target.",
        "Whenever ~ is dealt combat damage, put that many +1/+1 counters on it.",
        "Whenever ~ deals damage to an opponent, you gain that much life.",
        "Whenever ~ deals damage, you gain that much life.",
        "Whenever ~ deals combat damage to a player, draw that many cards.",
        "Whenever ~ deals combat damage to a player, you get that many {E}.",
        "Whenever ~ deals combat damage to a player, add that much {R}.",
        "Whenever ~ deals combat damage to a player or planeswalker, create that many Treasure tokens.",
        "Whenever equipped creature deals combat damage to a player, that player mills that many cards.",
        "Whenever a creature you control deals combat damage to a player, put that many +1/+1 counters on it.",
        "Whenever a creature is dealt damage, ~ deals that much damage to that creature's controller.",
        "Whenever you're dealt damage, put that many charge counters on ~.",
        "Whenever an opponent loses life, you gain that much life.",
        "Whenever you gain life, target opponent loses that much life."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.host = [Text.pack "equipped creature"]})

  Spec.it s "reads no amount where no event has one" $
    Foldable.for_
      [ "You gain that much life.",
        "Whenever ~ attacks, draw that many cards.",
        "When ~ enters, ~ deals that much damage to any target.",
        "Whenever a creature becomes tapped, you gain that much life."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- Events of players and of permanents together (CR 603.2).
  Spec.it s "reads what players and permanents do" $
    Foldable.for_
      [ "Whenever you cast your second spell each turn, draw a card.",
        "Whenever you cast your first enchantment spell each turn, draw a card.",
        "Whenever you cast your first spell during each opponent's turn, copy that spell. You may choose new targets for the copy.",
        "Whenever an opponent casts their second spell each turn, that player loses 2 life.",
        "Whenever you draw a card, ~ gets +1/+1 until end of turn.",
        "Whenever an opponent draws their second card each turn, that player loses 2 life.",
        "Whenever you sacrifice a token, scry 1.",
        "Whenever an opponent sacrifices a nontoken creature, that player gets two poison counters.",
        "Whenever you discard a noncreature, nonland card, draw a card.",
        "Whenever a player discards one or more cards, that player loses 1 life.",
        "Whenever one or more creatures you control deal combat damage to a player, goad target creature that player controls.",
        "Whenever one or more creatures you control deal combat damage to one or more players, proliferate.",
        "Whenever one or more creature cards leave your graveyard, draw a card.",
        "Whenever ~ becomes tapped, target player mills a card.",
        "Whenever equipped creature becomes tapped, untap it.",
        "Whenever another creature you control leaves the battlefield, you gain 1 life.",
        "When ~ enters or dies, draw a card.",
        "When ~ enters or leaves the battlefield, draw a card.",
        "Whenever a creature you control with a +1/+1 counter on it dies, draw a card.",
        "Whenever ~ attacks, draw a card. This ability triggers only once each turn."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.host = [Text.pack "equipped creature"]})

  -- What an instruction makes of an object (CR 613.1), for the turn or for good,
  -- and what a player gains control of.
  Spec.it s "reads what an instruction makes of an object" $
    Foldable.for_
      [ "~ becomes a 3/3 green Elf creature until end of turn. It's still a land.",
        "Until end of turn, ~ becomes a 2/2 red Goblin creature with haste. It's still a land.",
        "Target land you control becomes a 0/0 Elemental creature with haste that's still a land.",
        "Target land you control becomes an X/X Elemental creature until end of turn, where X is the number of creatures you control. It's still a land.",
        "Put a +1/+1 counter on target land you control. That land becomes a 0/0 Elemental creature that's still a land.",
        "Target creature becomes a black Zombie in addition to its other colors and types.",
        "Target artifact becomes an artifact creature with base power and toughness 5/5.",
        "Until end of turn, target creature becomes a Dragon with base power and toughness 4/4, flying, and trample.",
        "Until end of turn, target creature loses all abilities and becomes a blue Frog with base power and toughness 1/1.",
        "Target creature loses flying until end of turn.",
        "Permanents your opponents control lose hexproof and indestructible until end of turn.",
        "Target creature becomes black, gets +1/+0, and gains haste until end of turn.",
        "Creatures you control have base power and toughness 1/1 until end of turn.",
        "Creatures target player controls get -2/-0 and lose all creature types until end of turn.",
        "One or more target creatures become red until end of turn.",
        "Target spell or permanent becomes colorless.",
        "Target creature becomes all colors until end of turn.",
        "Target creature becomes the color of your choice until end of turn.",
        "Target land becomes the basic land type of your choice until end of turn.",
        "Target creature gains protection from the color of your choice until end of turn.",
        "Target land becomes a Swamp.",
        "Switch target creature's power and toughness until end of turn.",
        "Gain control of target creature until end of turn. Untap that creature. It gains haste until end of turn.",
        "Untap target creature and gain control of it until end of turn.",
        "Gain control of all creatures until end of turn. Untap those creatures.",
        "Target opponent gains control of target permanent you control.",
        "An opponent gains control of ~.",
        "Exchange control of target creature you control and target creature an opponent controls.",
        "Exchange control of two target creatures.",
        "{W}: ~ loses this ability and becomes an Aura enchantment with enchant creature. Attach it to target creature. You may pay {W} to end this effect."
      ]
      (inWording Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Land)})

  Spec.it s "reads what a static ability makes of an object" $
    Foldable.for_
      [ -- No instruction, which would say how long.
        "Enchanted creature loses all abilities.",
        "Enchanted creature loses all abilities and is a blue Frog creature with base power and toughness 1/1.",
        "Enchanted land is a 4/2 red Dragon creature with flying. It's still a land.",
        "All lands are 2/2 creatures that are still lands.",
        "All Goblins are black and are Zombies in addition to their other types.",
        "Enchanted creature gets +1/+1 and is a black Zombie in addition to its other colors and types.",
        "Creatures you control are black.",
        "All creatures lose all abilities and have base power and toughness 1/1.",
        "Enchanted land is every basic land type in addition to its other types.",
        "As long as it's your turn, ~ is a 3/3 Bear creature.",
        "As long as ~ isn't a creature, it has hexproof.",
        "You control enchanted creature."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Enchantment), Scope.host = fmap Text.pack ["enchanted creature", "enchanted land"]})

  Spec.it s "reads what can't be done for a time" $
    Foldable.for_
      [ "Target creature can't attack this turn.",
        "Target creature can't attack or block this turn.",
        "Creatures without flying can't block this turn.",
        "Creatures you control can't be blocked this turn.",
        "Target creature can't block ~ this turn.",
        "{T}: Tap target creature. It doesn't untap during its controller's next untap step.",
        "Whenever ~ blocks a creature, tap that creature. That creature doesn't untap during its controller's next untap step.",
        "Whenever ~ deals combat damage to a creature, tap that creature and it doesn't untap during its controller's next untap step.",
        "Tap all creatures target player controls. Those creatures don't untap during their controller's next untap step.",
        "Lands you control don't untap during your next untap step.",
        "{T}: Add {G}{G}. ~ doesn't untap during your next untap step.",
        "You may tap or untap target creature.",
        "You may tap or untap target artifact or creature.",
        "Players can't gain life this turn.",
        "Your opponents can't cast spells this turn.",
        "Target player can't cast creature spells this turn.",
        "Until your next turn, your opponents can't cast instant spells.",
        "Add {R}{R}. Until end of turn, you don't lose this mana as steps and phases end."
      ]
      (inWording Scope.empty)

  Spec.it s "reads what can't be done at all" $
    Foldable.for_
      [ "Players can't gain life.",
        "Your opponents can't cast spells during your turn.",
        "Players can't cast more than one spell each turn.",
        "Your opponents can't cast more than one noncreature spell each turn.",
        "Players can't search libraries.",
        "You can't lose the game and your opponents can't win the game.",
        "You don't lose unspent green mana as steps and phases end.",
        "You don't lose the game for having 0 or less life.",
        "Creature spells you control can't be countered.",
        "Untap all creatures you control during each other player's untap step.",
        "~ can't be the target of blue or black spells.",
        "~ can't be the target of spells or abilities your opponents control.",
        "~ can't be the target of nongreen spells or abilities from nongreen sources.",
        "Creatures can't be the targets of spells.",
        "~ can't block or be blocked by non-Spirit creatures.",
        "~ gets +1/+1 for each Equipment attached to it.",
        "Other creatures you control get +1/+1 for each Aura attached to ~."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Enchantment), Scope.host = [Text.pack "enchanted creature"]})

  -- CR 701.3, CR 303.4i.
  Spec.it s "reads what is attached to what" $ do
    Foldable.for_
      [ "When ~ enters, attach it to target creature you control.",
        "When ~ enters, create a 1/1 white Soldier creature token, then attach ~ to it.",
        "Attach target Equipment you control to target creature you control.",
        "When ~ enters, you may attach any number of Auras and Equipment you control to it.",
        "Whenever ~ attacks, attach an Equipment you control to it.",
        "Create a Monster Role token attached to target creature you control.",
        "Destroy target Aura attached to a creature.",
        "Destroy target Aura attached to a creature you control."
      ]
      (inWording Scope.empty)
    -- What was named before is still "it".
    let effects t = foldMap (\a -> case a of Ability.Triggered x -> Foldable.concatMap (Foldable.toList . Clause.effects) (foldMap (Foldable.toList . Mode.clauses) (Modal.modes (TriggeredAbility.modal x))); _ -> []) (Ability.parse Scope.empty (Text.pack t))
    Spec.assertEqWith s "the token" (filter (\e -> case e of Effect.Attach _ -> True; _ -> False) (effects "when ~ enters, create a 1/1 white soldier creature token, then attach ~ to it.")) [Effect.Attach (SlotName.MkSlotName (Text.pack "token"))]

  Spec.it s "reads what something gets instead" $
    Foldable.for_
      [ "Equipped creature gets +1/+1. If it's a Warrior, it gets +2/+1 instead.",
        "Equipped creature gets -2/-2. It gets -5/-5 instead as long as you control a Swamp."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.host = [Text.pack "equipped creature"]})

  Spec.it s "reads \"it\" as other than what is dealing it damage" $ do
    let text = "~ deals 3 damage to target creature. that creature deals damage equal to its power to it."
        dealt a = case a of
          Ability.Spell x -> do
            clause <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes x)
            Effect.DealDamage d <- Foldable.toList (Clause.effects clause)
            part <- Foldable.toList (DealDamage.parts d)
            pure (DamagePart.ref part)
          _ -> []
    Spec.assertEqWith s text (foldMap (drop 1 . dealt) (Ability.parse Scope.empty (Text.pack text))) [ObjectRef.InSlot Target.selfSlot]

  -- What "it" is there is what the sentence changes.
  Spec.it s "reads \"attached to it\" as of what is changed" $
    Foldable.for_
      [ ("~ gets +1/+1 for each aura attached to it.", Anchor.Source),
        ("each creature you control gets +1/+1 for each aura attached to it.", Anchor.Evaluated)
      ]
      ( \(text, anchor) ->
          Spec.assertEqWith
            s
            text
            ( do
                reading <- Ability.parse Scope.empty (Text.pack text)
                change <- case reading of Ability.Static x -> Static.changes x; _ -> []
                modification <- Foldable.toList (StaticAbility.modifications change)
                case modification of
                  Modification.ModifyPowerToughness c | Quantity.Count n <- ModifyPowerToughness.power c -> [Count.Type.filter n]
                  _ -> []
            )
            [Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.IsAttachedTo anchor]]
      )

  -- CR 608.2c.
  Spec.it s "reads what is done \"if you do\" to the end of its paragraph" $ do
    let clauses mode = fmap (Foldable.length . Clause.effects) (Foldable.toList (Mode.clauses mode))
        sizes t = foldMap (\a -> case a of Ability.Spell x -> fmap clauses (Foldable.toList (Modal.modes x)); _ -> []) (Ability.parse Scope.empty (Text.pack t))
    Spec.assertEqWith s "the same paragraph" (sizes "you may discard a card. if you do, draw two cards. you gain 1 life.") [[2]]
    Spec.assertEqWith s "the next paragraph" (sizes "you may discard a card. if you do, draw two cards.\nyou gain 1 life.") [[1, 1]]

  Spec.it s "reads nothing forbidden or attached that would be another" $
    Foldable.for_
      [ -- How long it is so for is not said.
        "target creature can't attack or block.",
        "target player can't cast spells.",
        -- Whose untap step it is, is whose they are.
        "creatures your opponents control don't untap during your next untap step.",
        "attach ~ to ~.",
        -- Nothing is attached to what no words say.
        "attach target equipment you control to it.",
        -- Another than its host (Crown of the Ages).
        "attach target aura attached to a creature to another creature.",
        -- "It" is the Equipment, which no slot holds (Unexpected Request).
        "gain control of target creature until end of turn. you may attach an equipment you control to that creature. if you do, unattach it.",
        -- A token for each card of a melded creature (Not Dead After All).
        "when ~ dies, return it to the battlefield, then create a wicked role token attached to it."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.pack text)) [])

  Spec.it s "reads no change of an object that says too little" $
    Foldable.for_
      [ -- How long the first lasts is said with the second.
        "all creatures become black and all lands become swamps until end of turn.",
        "until end of turn, all creatures become black and all lands become swamps.",
        -- CR 604.3: what defines the source is no change to it.
        "~ is all colors.",
        -- The land is no creature, and nothing else was named.
        "target land deals 3 damage to that creature.",
        -- Two card types that replace others, which CR 205.1b says nothing of.
        "target creature becomes an enchantment artifact.",
        -- It is no longer what it is said to still be.
        "target land becomes a 3/3 creature that's still a creature.",
        "~ becomes the color of your choice and gains protection from the creature type of your choice until end of turn."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.pack text)) [])

  -- CR 205.1a, CR 205.1b.
  Spec.it s "reads what an object keeps of what it was" $ do
    let changes text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          Effect.ModifyTarget x <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses mode)
          [ModifyTarget.modification x]
        typed = Modification.CardType
        creature how = Modification.CreatureSubtype how (Subtype.Listed ListedSubtype.Golem)
    Spec.assertEqWith s "nothing" (changes "target land becomes a golem creature.") [typed ChangeMode.Replace CardType.Creature, creature ChangeMode.Replace]
    Spec.assertEqWith s "all but creature types" (changes "target land becomes a golem artifact creature.") [typed ChangeMode.InAddition CardType.Artifact, typed ChangeMode.InAddition CardType.Creature, creature ChangeMode.Replace]
    Spec.assertEqWith s "all, said after it" (changes "target land becomes a golem creature. it's still a land.") [typed ChangeMode.InAddition CardType.Creature, creature ChangeMode.InAddition]
    Spec.assertEqWith s "all, said with it" (changes "target land becomes a golem creature in addition to its other types.") [typed ChangeMode.InAddition CardType.Creature, creature ChangeMode.InAddition]
    -- CR 611.2c: each instruction would take in noncreature artifacts anew.
    let bound text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          Effect.BindObjects x <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses mode)
          [BindObjects.slot x]
    Spec.assertEqWith s "a description it stops meeting, asked once" (Foldable.length (bound "all noncreature artifacts become 4/4 artifact creatures until end of turn.")) 1
    Spec.assertEqWith s "a description it goes on meeting" (bound "all lands become 4/4 creatures until end of turn. they're still lands.") []
    -- docs/decisions/whether-them-includes-a-permanent-whose-control-could-not-be-gained.md
    Spec.assertEqWith s "those a player gains control of, named before" (Foldable.length (bound "gain control of all creatures until end of turn. untap those creatures.")) 1
    Spec.assertEqWith s "what is lost before what is given with it" (take 1 (changes "until end of turn, target creature becomes a golem with base power and toughness 4/4, loses all abilities, and gains flying.")) [Modification.LoseAllAbilities Nothing]
    -- CR 702.11d.
    Spec.assertEqWith s "hexproof, with its variants" (changes "target creature loses hexproof until end of turn.") [Modification.LoseKeywordFamily KeywordFamily.Hexproof]

  -- CR 603.4, CR 608.2c: a condition of the ability, or of an instruction.
  Spec.it s "reads what an ability or an instruction asks first" $
    Foldable.for_
      [ "When ~ enters, if you cast it, draw a card.",
        "When ~ enters, if you cast it from your hand, draw a card.",
        "Whenever ~ attacks, if your team controls another Warrior, draw a card.",
        "At the beginning of your end step, if you control three or more creatures with different powers, draw a card.",
        "At the beginning of your upkeep, create a Food token. Then if you're the monarch, draw a card.",
        "As long as you control your commander, other creatures you control have melee.",
        "As long as ~ is monstrous, it has hexproof.",
        "As long as ~ is paired with another creature, each of those creatures has flying.",
        "Creatures you control with counters on them have trample.",
        "Warriors your team controls have haste.",
        "~ enters with an indestructible counter on it if you cast it from your hand.",
        "You may have ~ enter as a copy of any creature on the battlefield."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  -- CR 608.2i, CR 601.2h, CR 702.33: what an "if", "unless", "as long as" or a
  -- restriction asks, of this turn's history, the players, the source and how it
  -- was cast.
  Spec.it s "reads what a permanent's condition asks" $
    Foldable.for_
      [ "When ~ enters, if it was kicked, draw a card.",
        "When ~ enters, if it was kicked with its {1}{G} kicker, draw a card.",
        "When ~ enters, if it was bargained, draw a card.",
        "When ~ enters, if evidence was collected, draw a card.",
        "When ~ enters, if tribute wasn't paid, draw a card.",
        "When ~ enters, if {R} was spent to cast it, draw a card.",
        "When ~ enters, if {W}{W} was spent to cast it, draw a card.",
        "When ~ enters, if at least three red mana was spent to cast it, draw a card.",
        "When ~ enters, if mana from a Treasure was spent to cast it, draw a card.",
        "When ~ enters, if an opponent controls more lands than you, draw a card.",
        "When ~ leaves the battlefield, if it had counters on it, draw a card.",
        "When ~ leaves the battlefield, if it had a +1/+1 counter on it, draw a card.",
        "Whenever you cast a spell, if five or more mana was spent to cast that spell, draw a card.",
        "Whenever a player casts a spell, if it's not their turn, draw a card.",
        "Whenever ~ attacks, if you attacked with creatures with total power 6 or greater this combat, draw a card.",
        "At the beginning of your end step, if a permanent left the battlefield under your control this turn, draw a card.",
        "At the beginning of your end step, if two or more nonland permanents entered the battlefield under your control this turn, draw a card.",
        "At the beginning of your end step, if two or more creatures died under your control this turn, draw a card.",
        "At the beginning of your end step, if a nonland permanent left the battlefield this turn or a spell was warped this turn, draw a card.",
        "At the beginning of your end step, if a card left your graveyard this turn, draw a card.",
        "At the beginning of your end step, if you descended this turn, draw a card.",
        "At the beginning of your end step, if you gained 3 or more life this turn, draw a card.",
        "At the beginning of your end step, if you gained or lost life this turn, draw a card.",
        "At the beginning of your end step, if an opponent lost life this turn, draw a card.",
        "At the beginning of your end step, if an opponent has three or more poison counters, draw a card.",
        "At the beginning of your end step, if you've completed a dungeon, draw a card.",
        "At the beginning of your end step, if you control a Desert or there is a Desert card in your graveyard, draw a card.",
        "At the beginning of your end step, if you control an artifact and you control an enchantment, draw a card.",
        "At the beginning of your upkeep, if ~ is in your graveyard, draw a card.",
        "Whenever a creature you control enters, draw a card. If this is the second time this ability has resolved this turn, you gain 2 life.",
        "~ gets +1/+1 as long as you have the city's blessing.",
        "~ can't attack or block unless you have max speed.",
        "~ gets +1/+1 as long as an opponent has eight or more cards in their graveyard.",
        "~ gets +1/+1 as long as you control exactly one creature.",
        "~ gets +1/+1 as long as it has three or more +1/+1 counters on it.",
        "~ gets +1/+1 as long as it's equipped.",
        "~ has first strike during your turn.",
        "As long as ~ is in your graveyard and you control a Mountain, creatures you control have haste.",
        "~ enters tapped unless a player has 13 or less life.",
        "If ~ was kicked, it enters with two +1/+1 counters on it.",
        "If ~ was kicked, it enters with two +1/+1 counters on it and with flying.",
        "~ enters with a +1/+1 counter on it if a permanent left the battlefield under your control this turn.",
        "{T}: Draw a card. Activate only if you control an artifact.",
        "{T}: Draw a card. Activate only if creatures you control have total power 8 or greater.",
        "Whenever ~ attacks while saddled, draw a card.",
        "Whenever a permanent you control is turned face up, if it's a creature, draw a card.",
        "When ~ enters, untap another target creature you control. If that creature is a Bear, draw a card.",
        "When ~ enters and whenever it attacks while saddled, draw a card.",
        "Whenever you cast a spell during your turn, draw a card.",
        "Whenever ~ becomes tapped during your turn, untap it.",
        "Your opponents can't cast spells during your turn.",
        "Saproling creatures and other Treefolk creatures get +1/+1.",
        "Max speed — {T}: Add {C}{C}.",
        "Max speed — Whenever you draw a card, you gain 1 life.",
        "Max speed — Spells you cast cost {1} less to cast.",
        "~ has trample as long as you control an artifact. Otherwise, it has reach.",
        "When ~ enters, sacrifice it unless {U} was spent to cast it.",
        "When ~ enters, draw a card if you control an artifact.",
        "When ~ enters, sacrifice it. When you do, target player draws a card.",
        "When ~ leaves the battlefield, you may exile it. When you do, target player draws a card."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  -- CR 608.2c: one thing done, or another in its place.
  Spec.it s "reads what a spell does instead or otherwise" $ do
    Foldable.for_
      [ "~ deals 2 damage to any target. If ~ was kicked, it deals 4 damage instead.",
        "~ deals 3 damage to target creature. If you attacked this turn, ~ deals 5 damage instead.",
        "Target creature gets -2/-2 until end of turn. If ~ was kicked, that creature gets -5/-5 until end of turn instead.",
        "Draw two cards. If you control an artifact, draw three cards instead.",
        "Create two 1/1 white Soldier creature tokens. If ~ was kicked, create four of those tokens instead.",
        "Target creature gets +3/+1 until end of turn. If it's your turn, that creature gains trample until end of turn. Otherwise, it gains first strike until end of turn.",
        "Draw a card. If the gift was promised, draw a card.",
        "Destroy target artifact or creature. If it was a Vehicle, draw a card.",
        "Counter target spell if it's red.",
        "Return target nonland permanent to its owner's hand. If you controlled that permanent, draw a card.",
        "Exile target card from a graveyard. If it was a creature card, draw a card.",
        "Draw a card if ~ was cast from a graveyard.",
        "Draw a card. If you cast ~ during your main phase, you gain 2 life.",
        "Discard a card. If you do, draw a card.",
        "You may sacrifice a Food. If you do, draw two cards. Otherwise, draw a card.",
        "You may pay {2}. If you don't, you lose 2 life.",
        "Counter target spell. If that spell is countered this way, exile it instead of putting it into its owner's graveyard.",
        "Choose one. If ~ was kicked, choose both instead. • Draw a card. • You gain 2 life."
      ]
      (inWording Scope.empty)

  let -- Each clause of a spell's one mode, with what it asks.
      gates text = do
        Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
        [foldMap (fmap Clause.condition . Foldable.toList . Mode.clauses) (Modal.modes m)]
      asks q comparison k = Just (Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k)))

  -- CR 608.2c, CR 608.2h: what the first clause might change is worked out once,
  -- ahead of both, and what it can't is asked of each.
  Spec.it s "reads an \"instead\" as decided once" $ do
    let asked = Quantity.InSlot (SlotName.MkSlotName (Text.pack "asked"))
        kicked = Quantity.TimesPaid (KeywordDesignator.Printed (Just KeywordFamily.Kicker))
    Spec.assertEqWith s "a board" (gates "Draw a card. If you control an artifact, draw two cards instead.") [[Nothing, asks asked Comparison.Exactly 0, asks asked Comparison.AtLeast 1]]
    Spec.assertEqWith s "a cost paid" (gates "Draw a card. If ~ was kicked, draw two cards instead.") [[asks kicked Comparison.Exactly 0, asks kicked Comparison.AtLeast 1]]
    Spec.assertEqWith s "otherwise" (gates "If you control an artifact, draw two cards. Otherwise, draw a card.") [[Nothing, asks asked Comparison.AtLeast 1, asks asked Comparison.Exactly 0]]

  -- "It" dealing damage is the spell the "if" named, not the target before it.
  Spec.it s "reads \"it\" after \"if ~ was kicked\" as the spell" $ do
    let dealers = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack "tap target creature. if ~ was kicked, it deals 2 damage to any target.")
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Effect.DealDamage d <- Foldable.toList (Clause.effects c)
          [DealDamage.dealer d]
    Spec.assertEqWith s "the dealer" dealers [Nothing]

  -- A spell is on no battlefield, so what it is is asked of the spell itself, and
  -- of a permanent on the battlefield.
  Spec.it s "reads what a spell is as of the spell" $ do
    let zones text = do
          cs <- gates text
          Just (Condition.Compares (Compares.MkCompares (Quantity.Count c) _ _)) <- cs
          [case Count.Type.scope c of Scope.Type.InZone z -> Just (InZone.zone z); _ -> Nothing]
    Spec.assertEqWith s "a spell" (zones "Counter target spell if it's red.") [Nothing]
    Spec.assertEqWith s "a permanent" (zones "Destroy target permanent if it's red.") [Just Zone.Battlefield]

  Spec.it s "reads no condition where it has no place" $
    Foldable.for_
      [ -- CR 603.4: an "if" right after the event is the ability's own.
        "Whenever ~ attacks, if you control an artifact, draw a card. Otherwise, you lose 1 life.",
        -- CR 601.2c: only a cost paid says which targets are chosen.
        "Tap target creature. If you control an artifact, instead tap two target creatures.",
        -- Nothing was cast, or kicked, by a permanent's static ability.
        "~ gets +1/+1 as long as it was kicked.",
        "~ gets +1/+1 as long as X is 5 or more.",
        "Max speed — ~ gets +1/+1 as long as you control an artifact.",
        -- What a spell itself was has no wording for a permanent.
        "When ~ enters, if ~ was cast from a graveyard, draw a card.",
        -- CR 603.7: nothing is returned until the next end step.
        "Target creature can't be blocked this turn. Return that creature to its owner's hand at the beginning of the next end step. If you do, draw a card.",
        -- CR 614.6: what is exiled instead was not returned.
        "Return target creature card from your graveyard to the battlefield. When you do, ~ deals 3 damage to any target."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty {Scope.permanent = List.isPrefixOf "~" text || List.isPrefixOf "Wh" text} (Text.toLower (Text.pack text))) [])

  -- CR 113.3, CR 111.3: an ability in quotation marks, which something gives or a
  -- token is created with, each read one way and worded the same. "~" is the source
  -- outside the quotation, and what grants the ability by name inside it.
  Spec.it s "reads a quoted ability" $
    Foldable.for_
      [ "Enchanted creature has \"{T}: ~ deals 1 damage to any target.\"",
        "Enchanted creature gets +2/+2 and has \"{2}{R}: This creature gets +1/+0 until end of turn.\"",
        "Enchanted creature has \"This creature can't block.\"",
        "Creatures you control have \"Whenever this creature deals combat damage to a player, draw a card.\"",
        "Lands you control have \"{T}: Add one mana of any color.\"",
        "Equipped creature has \"{T}: This creature deals 1 damage to any target\" and \"{T}, Sacrifice ~: ~ deals 3 damage to any target.\"",
        "Equipped creature has \"{T}, Unattach ~: It deals 1 damage to any target.\"",
        "Equipped creature has \"{1}, {T}: Tap target creature. Return ~ to its owner's hand.\"",
        "Enchanted creature has flying, trample, and \"When this creature dies, you lose 6 life.\"",
        "Creatures you control have flying, \"When this creature dies, you lose 6 life,\" and \"At the beginning of your upkeep, draw a card.\"",
        "All creatures have \"Cumulative upkeep {1}.\"",
        "As long as ~ is paired with another creature, each of those creatures has \"When this creature dies, draw a card.\"",
        "Until end of turn, target creature gains \"Whenever this creature deals combat damage to a player, draw a card.\"",
        "Until end of turn, target creature gets +2/+0 and gains \"When this creature dies, draw a card.\" You gain 2 life.",
        "Create two 1/1 black Rat creature tokens with \"This token can't block.\"",
        "Create a 0/0 colorless Construct artifact creature token with \"This token gets +1/+1 for each artifact you control.\"",
        "Create a 1/1 red Goblin creature token with haste and \"When this token dies, it deals 1 damage to any target.\" Draw a card.",
        "Create a 1/1 colorless Pilot creature token with \"This token saddles Mounts and crews Vehicles as though its power were 2 greater.\"",
        "Create a 1/1 red Pirate creature token with \"This token can't block\" and \"Creatures you control attack each combat if able.\""
      ]
      ( \text -> do
          let scope = Scope.empty {Scope.permanent = True, Scope.host = filter (\h -> Text.isInfixOf h (Text.toLower (Text.pack text))) (fmap Text.pack ["enchanted creature", "equipped creature"])}
              card = Text.pack "Zyx"
              printed_ = Text.replace (Text.pack Reference.self) card (Text.pack text)
              read_ = Ability.parse scope (Normalise.fullReferences (CardName.MkCardName card) (Text.toLower printed_))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem printed_ . Ability.render card scope) read_) (text <> ": worded otherwise")
      )

  -- CR 201.5a, CR 113.7: the name is what grants the ability, and "this creature"
  -- is what has it.
  Spec.it s "reads the name in a quoted ability as what grants it" $ do
    let dealers text = do
          Ability.Static x <- Ability.parse Scope.empty {Scope.permanent = True} (Normalise.fullReferences (CardName.MkCardName (Text.pack "Zyx")) (Text.toLower (Text.pack text)))
          Modification.GainAbility (GrantedAbility.Activated a) <- foldMap (Foldable.toList . StaticAbility.modifications) (Static.changes x)
          m <- Foldable.toList (Modal.modes (ActivatedAbility.modal a))
          Effect.DealDamage d <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses m)
          [DealDamage.dealer d]
    Spec.assertEqWith s "this creature" (dealers "Equipped creature has \"{T}: This creature deals 1 damage to any target.\"") [Nothing]
    Spec.assertEqWith s "the name" (dealers "Equipped creature has \"{T}: Zyx deals 1 damage to any target.\"") [Just Target.grantingSlot]
    Spec.assertEqWith s "it, once the cost unattaches it" (dealers "Equipped creature has \"{T}, Unattach Zyx: It deals 1 damage to any target.\"") [Just Target.grantingSlot]
    Spec.assertEqWith s "the name, once it is sacrificed" (dealers "Equipped creature has \"{T}, Sacrifice Zyx: Zyx deals 1 damage to any target.\"") [Just Target.sacrificedSlot]

  Spec.it s "reads no quoted ability where the words are not its own" $
    Foldable.for_
      [ -- Nothing grants a token its abilities (CR 111.3), so none names what does.
        "create a 1/1 red goblin creature token with \"when ~ dies, ^ deals 1 damage to any target.\"",
        -- Nor does anything grant an ability in no quotation.
        "{t}: ^ deals 1 damage to any target.",
        -- Whom the words outside the quotation name is no one in it.
        "target player loses 2 life. until end of turn, lands you control gain \"{t}: that player draws a card.\"",
        "enchanted creature has \"{t}: draw a card.",
        "enchanted creature has \"win a coin toss.\""
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack text)) [])

  Spec.it s "reads instructions given for each of something" $
    Foldable.for_
      [ "Create a token that's a copy of target artifact.",
        "Create a tapped token that's a copy of target creature you control.",
        "Each opponent sacrifices a creature of their choice.",
        "Target player sacrifices two creatures of their choice.",
        "Each other player draws a card.",
        "Create a number of Food tokens equal to the number of opponents you have.",
        "Exile the top card of your library. You may play that card this turn.",
        "Exile the top two cards of your library. Until the end of your next turn, you may play those cards.",
        "Each creature gets -X/-X until end of turn, where X is the amount of life you gained this turn.",
        "For each creature you control, add {G} and you gain 1 life.",
        "Each player reveals the top card of their library. For each nonland card revealed this way, create a Map token. Then each player draws a card.",
        "Starting with you, each player votes for time or knowledge. If time gets more votes, take an extra turn after this one. If knowledge gets more votes or the vote is tied, draw three cards.",
        "Starting with you, each player votes for sprout or harvest. You gain 3 life for each harvest vote.",
        "Choose three. You may choose the same mode more than once. \8226 Draw a card. \8226 Proliferate."
      ]
      (inWording Scope.empty)

  -- CR 701.20a, CR 701.13a: cards turned over from the top of a library, and what
  -- becomes of them.
  Spec.it s "reads cards revealed and exiled from the top of a library" $
    Foldable.for_
      [ "Reveal the top four cards of your library. Put all land cards revealed this way into your hand and the rest into your graveyard.",
        "Reveal the top five cards of your library. You may put a creature card and/or a land card from among them into your hand. Put the rest into your graveyard.",
        "Reveal cards from the top of your library until you reveal a creature card. Put that card onto the battlefield and the rest on the bottom of your library in a random order.",
        "Reveal cards from the top of your library until you reveal two land cards. Put those land cards into your hand and the rest into your graveyard.",
        "Reveal the top card of your library. If it's a creature card, put it onto the battlefield. Otherwise, put it into your graveyard.",
        "Reveal the top card of your library. You lose life equal to its mana value.",
        "Reveal the top five cards of your library. An opponent separates those cards into two piles. Put one pile into your hand and the other into your graveyard.",
        "Target player reveals cards from the top of their library until they reveal a land card, then puts the revealed cards into their graveyard.",
        "Target opponent exiles the top three cards of their library.",
        "Exile the top card of target opponent's library. You may play that card for as long as it remains exiled, and mana of any type can be spent to cast that spell.",
        "Exile the top two cards of your library. Choose one of them. Until the end of your next turn, you may play that card.",
        "Exile cards from the top of your library until you exile a nonland card. You may cast that card without paying its mana cost.",
        "Exile the top three cards of your library. You may cast any number of spells from among them without paying their mana costs.",
        "You may play the exiled card without paying its mana cost if you attacked this turn.",
        "Look at the top card of target opponent's library, then exile it face down.",
        "Mill four cards. You may put a land card from among them into your hand. If you didn't put a card into your hand this way, draw a card.",
        "Target player mills half their library, rounded down."
      ]
      (inWording Scope.empty)

  -- CR 701.23a, CR 701.24a, CR 401.7.
  Spec.it s "reads searches, shuffles and cards put onto a library" $
    Foldable.for_
      [ "Search your library for up to two basic land cards, put them onto the battlefield tapped, then shuffle.",
        "Search your library for any number of Elf cards, reveal them, put them into your hand, then shuffle.",
        "Search your library for a card, put it into your graveyard, then shuffle.",
        "Search your library and/or graveyard for an artifact card, reveal it, and put it into your hand. If you search your library this way, shuffle.",
        "Search target opponent's library for a creature card and put it onto the battlefield under your control. Then that player shuffles.",
        "Exile target land. Search its controller's graveyard, hand, and library for all cards with the same name as that land and exile them. Then that player shuffles.",
        "Destroy target creature. Its controller may search their library for a basic land card, put it onto the battlefield, then shuffle.",
        "Each opponent may search their library for a basic land card, put it onto the battlefield tapped, then shuffle.",
        "Shuffle your hand and graveyard into your library.",
        "Each player shuffles the cards from their hand into their library, then draws that many cards.",
        "Draw three cards, then put two cards from your hand on top of your library in any order.",
        "Target opponent puts a card from their hand on top of their library.",
        "Shuffle target creature into its owner's library.",
        "Put target creature into its owner's library second from the top.",
        "Target creature's owner puts it on their choice of the top or bottom of their library.",
        "Manifest the top card of your library, then put two +1/+1 counters on it.",
        "Exile target creature. Its controller cloaks the top card of their library.",
        "You may play lands and cast creature spells from the top of your library."
      ]
      (inWording Scope.empty)

  -- What was put elsewhere by its description is none of "the rest" though it
  -- could not go there, and "that card" is the card revealed, not the source
  -- named since.
  Spec.it s "reads the rest, and that card, as of the cards turned over" $ do
    let moved text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          Effect.MoveToZone e <- foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
          [MoveToZone.ref e]
        land = Filter.HasCardType CardType.Land
        shown = SlotName.MkSlotName (Text.pack "shown")
        among f = ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong shown f False)
    Spec.assertEqWith s "the rest" (moved "Reveal cards from the top of your library until you reveal a land card. Put that card onto the battlefield and the rest into your graveyard.") [among land, among (Filter.Not land)]
    Spec.assertEqWith s "the rest of those picked from" (drop 1 (moved "Reveal cards from the top of your library until you reveal two land cards. Put one of them into your hand and the rest into your graveyard.")) [ObjectRef.InSlot shown]
    Spec.assertEqWith s "that card" (moved "Reveal the top card of your library. ~ gets +1/+1 until end of turn. Put that card into your hand.") [ObjectRef.InSlot shown]

  -- What a search put onto the battlefield is what is spoken of after it, never the
  -- source, which "it" would have been before.
  Spec.it s "reads it, after a search, as the card found" $ do
    let effects text = do
          Ability.Triggered t <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
        hasty text = do
          Effect.ModifyTarget m <- effects text
          [ModifyTarget.ref m]
        found text = do
          Effect.Search x <- effects text
          foldMap pure (Search.slot x)
        slot = SlotName.MkSlotName (Text.pack "found")
        put = "When ~ enters, search your library for a creature card, put it onto the battlefield, then shuffle. "
        kept = "When ~ enters, search your library for a creature card, reveal it, put it into your hand, then shuffle. "
    Spec.assertEqWith s "the card gains haste" (hasty (put <> "It gains haste.")) [ObjectRef.InSlot slot]
    Spec.assertEqWith s "the search holds it" (found (put <> "It gains haste.")) [slot]
    Spec.assertEqWith s "nothing holds a card nobody speaks of" (found (put <> "~ gains haste.")) []
    Spec.assertBool s (Foldable.notElem (ObjectRef.InSlot slot) (hasty (kept <> "It gains haste."))) "not of a card put into a hand"

  -- CR 201.2: a name is cased as the card's own text has it, and ends where the
  -- sentence goes on.
  Spec.it s "reads the name of a card searched for" $ do
    let names text = do
          (_, reading : _) <- Oracle.readings (Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Sorcery) []) Nothing Nothing Map.empty)
          Ability.Spell m <- [reading]
          Effect.Search x <- foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
          [Search.filter x]
        name = Filter.HasName . CardName.MkCardName . Text.pack
    Spec.assertEqWith s "one" (names "Search your library for a card named Jace, the Mind Sculptor, reveal it, put it into your hand, then shuffle.") [name "Jace, the Mind Sculptor"]
    Spec.assertEqWith s "either" (names "Search your library for a card named Festering Newt or Bubbling Cauldron, put it onto the battlefield tapped, then shuffle.") [Filter.Or [name "Festering Newt", name "Bubbling Cauldron"]]

  -- A power may be below zero (CR 107.1b), as no number of things counted may.
  Spec.it s "holds at most none for none of a tally alone" $ do
    let same measured =
          let asked comparison = Meaning.canonical (Meaning.tagged "Compares" (Meaning.object [("comparison", Value.string comparison), ("measured", measured), ("threshold", Meaning.tagged "Literal" (Value.integer 0))]))
           in asked "AtMost" == asked "Exactly"
        count aggregation = Meaning.tagged "Count" (Meaning.object [("aggregation", aggregation)])
    Spec.assertBool s (same (count (Meaning.tag "Members"))) "creatures"
    Spec.assertBool s (not (same (count (Meaning.tagged "Total" (Meaning.tag "Power"))))) "their total power"
    Spec.assertBool s (not (same (count (Meaning.tagged "Greatest" (Meaning.tag "Power"))))) "the greatest power among them"

  -- An empty library reveals no card, so that "otherwise" draws one
  -- (docs/decisions/whether-enduring-renewal-draws-when-it-reveals-nothing.md):
  -- it asks for no land card, not for a card that is no land.
  Spec.it s "reads what is done otherwise as done with nothing revealed" $ do
    let asked text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          Condition.Compares (Compares.MkCompares _ comparison threshold) <- Foldable.concatMap (Maybe.mapMaybe Clause.condition . Foldable.toList . Mode.clauses) (Modal.modes m)
          pure (comparison, threshold)
    Spec.assertEqWith s "a land card, or none" (asked "Reveal the top card of your library. If it's a land card, put it onto the battlefield. Otherwise, draw a card.") [(Comparison.AtLeast, Quantity.Literal 1), (Comparison.Exactly, Quantity.Literal 0)]

  Spec.it s "reads no pile where the words are of none" $
    Foldable.for_
      [ "Put the rest into your graveyard.",
        "You may play those cards this turn.",
        -- Only what you have looked at may you go on looking at (CR 406.3).
        "Reveal the top card of your library. Exile it face down.",
        "Search your library for up to two basic land cards, put it onto the battlefield tapped, then shuffle."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 615.1, CR 614.9, CR 614.3: as an instruction, for the turn.
  Spec.it s "reads amounts" $
    Foldable.for_
      [ "Target creature gets +1/+1 until end of turn for each creature you control.",
        "Target creature gets -1/-1 until end of turn for each Swamp you control.",
        "Whenever ~ becomes blocked, it gets +2/+2 until end of turn for each creature blocking it.",
        "Whenever ~ becomes blocked, it gets -1/-1 until end of turn for each creature blocking it beyond the first.",
        "~ gets +X/+X, where X is the number of artifacts you control.",
        "Counter target spell unless its controller pays {1} for each card in your hand.",
        "Counter target spell unless its controller pays {X}, where X is ~'s power.",
        "Counter target spell unless its controller pays {2} plus an additional {2} for each creature you control.",
        "{T}: Add {G} for each creature you control.",
        "{T}: Add an amount of {G} equal to ~'s power.",
        "~ deals X damage to any target, where X is 2 plus the number of artifacts you control.",
        "~ deals damage to target creature equal to twice the number of creatures you control.",
        "You gain X life, where X is the number of cards in your hand minus 4.",
        "Target player loses X life, where X is 3 minus the number of cards in their hand.",
        "Create X 1/1 red Goblin creature tokens, where X is half the number of Mountains you control, rounded down.",
        "Target player loses half their life, rounded up.",
        "You gain X plus 3 life.",
        "Each opponent loses 3 life. You gain life equal to the life lost this way.",
        "Discard any number of cards, then draw that many cards.",
        "Sacrifice any number of creatures. You gain 2 life for each creature sacrificed this way.",
        "{T}, Remove any number of charge counters from ~: Add {G} for each charge counter removed this way.",
        "Double the number of +1/+1 counters on ~.",
        "Double the number of +1/+1 counters on each creature you control.",
        "Double the number of each kind of counter on target creature.",
        "Double target creature's power until end of turn.",
        "Double the power and toughness of each creature you control until end of turn.",
        "Your life total becomes 10.",
        "Exchange life totals with target opponent.",
        "Put a number of +1/+1 counters on ~ equal to the number of lands you control.",
        "Each creature you control assigns combat damage equal to its toughness rather than its power.",
        "Creatures can't attack you unless their controller pays {2} for each creature they control that's attacking you."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.antecedent = []})

  Spec.it s "reads no amount or choice that would be another" $
    Foldable.for_
      [ -- Each attacker's own defending player (CR 508.5a).
        "Each attacking creature gets +1/+0 until end of turn for each land defending player controls.",
        -- The X is the keyword's cost's, which the words do not define.
        "~ has ward {X}, where X is your life total.",
        "You gain life equal to the life lost this way.",
        "Draw a card for each card discarded this way.",
        "{T}: Add {G} for each charge counter removed this way.",
        "Counter target spell unless its controller pays {3} plus an additional {2} for each creature you control."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))) [])

  Spec.it s "reads a card declined as put the other way" $ do
    -- Each move of a card on top of the library, with what else is asked of it.
    let moves text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Just (Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal 1))) <- [Clause.condition c]
          Filter.And (Filter.IsBound _ : asked) <- [Count.Type.filter n]
          Effect.MoveToZone move <- Foldable.toList (Clause.effects c)
          pure (asked, MoveToZone.zone move)
        land = Filter.HasCardType CardType.Land
    -- Fecund Greenshell's ruling: declined, the land is put into your hand.
    Spec.assertEqWith s "you may" (moves "Look at the top card of your library. If it's a land card, you may put it onto the battlefield tapped. Otherwise, put it into your hand.") [([land], Zone.Battlefield), ([], Zone.Hand)]
    Spec.assertEqWith s "you must" (moves "Look at the top card of your library. If it's a land card, put it onto the battlefield tapped. Otherwise, put it into your hand.") [([land], Zone.Battlefield), ([Filter.Not land], Zone.Hand)]

  Spec.it s "reads a price as of the instruction it follows alone" $ do
    -- CR 118.12a: the counter is put whatever is paid.
    let gated a = case a of
          Ability.Spell m -> fmap (fmap (Maybe.isJust . Clause.payGate) . Foldable.toList . Mode.clauses) (Foldable.toList (Modal.modes m))
          _ -> []
    Spec.assertEq s (fmap gated (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "put a +1/+1 counter on ~, then sacrifice ~ unless you pay {1}."))) [[[False, True]]]

  Spec.it s "reads what prevents, redirects or replaces for a turn" $
    Foldable.for_
      [ "Prevent the next 3 damage that would be dealt to any target this turn.",
        "Prevent the next 1 combat damage that would be dealt to you this turn.",
        "Prevent the next 1 damage that would be dealt to each creature and each player this turn.",
        "Prevent the next 4 damage that would be dealt this turn to any number of targets, divided as you choose.",
        "Prevent the next X damage that would be dealt to target creature this turn. For each 1 damage prevented this way, put a +1/+1 counter on that creature.",
        "Prevent the next 3 damage that would be dealt to you and permanents you control this turn. If damage is prevented this way, ~ deals that much damage to any target.",
        "Prevent the next 3 damage that would be dealt to any target this turn. You gain life equal to the damage prevented this way.",
        "Prevent all combat damage that would be dealt this turn.",
        "Prevent all combat damage that would be dealt by target attacking creature this turn.",
        "Prevent all combat damage that would be dealt to and dealt by target creature this turn.",
        "Prevent all damage that would be dealt to you this turn by a source of your choice.",
        "Prevent all damage that would be dealt to creatures you control this turn.",
        "The next time a red source of your choice would deal damage to you this turn, prevent that damage.",
        "The next time a source of your choice would deal damage to you this turn, that damage is dealt to ~ instead.",
        "The next 1 damage that would be dealt to ~ this turn is dealt to target creature you control instead.",
        "The next time you would draw a card this turn, each opponent discards a card instead.",
        "Damage can't be prevented this turn. ~ deals 3 damage to any target.",
        "~ deals 4 damage to target creature. The damage can't be prevented.",
        "~ deals 3 damage to target creature. If that creature would die this turn, exile it instead.",
        "~ deals 3 damage to target creature or planeswalker. If that creature or planeswalker would die this turn, exile it instead.",
        "~ deals 3 damage to any target. If a creature dealt damage this way would die this turn, exile it instead.",
        "~ deals 3 damage to any target. A creature dealt damage this way can't be regenerated this turn.",
        "~ deals 2 damage to any target. If a player is dealt damage this way, scry 1.",
        "~ deals 1 damage to each creature. If a Dragon is dealt damage this way, destroy it."
      ]
      (inWording Scope.empty)

  -- CR 614.1a, CR 615.1: as an ability of a permanent.
  Spec.it s "reads what a permanent prevents or replaces" $
    Foldable.for_
      [ "Prevent all damage that would be dealt to ~ by creatures.",
        "Prevent all combat damage that would be dealt to and dealt by enchanted creature.",
        "Prevent all noncombat damage that would be dealt to other creatures you control.",
        "All damage that would be dealt to you is dealt to ~ instead.",
        "As long as ~ is untapped, if a creature would deal combat damage to you, prevent 1 of that damage.",
        "If a source you control would deal damage to an opponent or a permanent an opponent controls, it deals that much damage plus 2 instead.",
        "If a source would deal damage to enchanted creature, prevent X of that damage, where X is the number of creatures you control.",
        "If damage would be dealt to ~, prevent that damage and put that many +1/+1 counters on it.",
        "Damage that would reduce your life total to less than 1 reduces it to 1 instead.",
        "Combat damage that would be dealt by creatures you control can't be prevented.",
        "If a nontoken creature an opponent controls would die, exile it instead.",
        "If a card or token would be put into a graveyard from anywhere, exile it instead.",
        "If you would gain life, you gain that much life plus 1 instead.",
        "If an opponent would gain life, that player loses that much life instead.",
        "If you would draw a card except the first one you draw in each of your draw steps, draw two cards instead.",
        "If you would draw a card while you have no cards in hand, instead you draw two cards and you lose 1 life.",
        "If one or more tokens would be created under your control, twice that many of those tokens are created instead.",
        "If one or more tokens would be created under your control, those tokens plus a Food token are created instead.",
        "If one or more +1/+1 counters would be put on a creature you control, that many plus one +1/+1 counters are put on it instead.",
        "If ~ would enter, sacrifice two untapped lands instead. If you do, put ~ onto the battlefield. If you don't, put it into its owner's graveyard."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.host = [Text.pack "enchanted creature"]})

  Spec.it s "reads nothing prevented or dealt this way where nothing was" $
    Foldable.for_
      [ "If a creature dealt damage this way would die this turn, exile it instead.",
        "Draw a card. If a player is dealt damage this way, scry 1.",
        "If a Dragon is dealt damage this way, destroy it. ~ deals 1 damage to each creature.",
        "Draw a card. You gain life equal to the damage prevented this way.",
        "Draw a card. When damage is prevented this way, you gain that much life.",
        "Draw a card. When a creature dealt damage this way dies this turn, scry 1."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- What the engine tells apart and the words say in passing.
  Spec.it s "reads what a prevention or replacement effect covers" $ do
    let permanently text = do
          Ability.Replacing rs <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          rs
        zones = fmap PrintedReplacement.functionsFrom . permanently
        each text = do
          ReplacementEffect.DamageR r <- fmap PrintedReplacement.effect (permanently text)
          [DamageR.eachSource r]
        instructed text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          x <- Foldable.toList (Modal.modes m)
          foldMap (Foldable.toList . Clause.effects) (Mode.clauses x)
        named text = do
          Effect.DealDamage d <- instructed text
          [DealDamage.damaged d]
    Spec.assertEqWith s "CR 700.4: it dies from the battlefield alone" (zones "If ~ would die, exile it instead.") [Set.empty]
    Spec.assertEqWith s "CR 113.6: from anywhere is from every zone" (zones "If ~ would be put into a graveyard from anywhere, exile it instead.") [Set.fromList [Zone.Library, Zone.Hand, Zone.Graveyard, Zone.Battlefield, Zone.Stack, Zone.Exile, Zone.Command]]
    Spec.assertEqWith s "damage dealt at once is one event" (each "If damage would be dealt to you, prevent that damage.") [False]
    Spec.assertEqWith s "or one for each source" (each "If a source would deal damage to you, prevent that damage.") [True]
    let shields = do
          Effect.NextDamageInstance i <- instructed "The next time a red source of your choice would deal damage this turn, prevent that damage."
          [(NextDamageInstance.whoRecipient i, NextDamageInstance.whatRecipient i)]
    Spec.assertEqWith s "a shield naming no recipient covers them all" shields [(Just PlayerRelation.AnyPlayer, Just (Filter.And []))]
    Spec.assertEqWith s "what was dealt damage is named where asked for" (named "~ deals 3 damage to each creature. If a creature dealt damage this way would die this turn, exile it instead.") [Just (SlotName.MkSlotName (Text.pack "damaged"))]
    Spec.assertEqWith s "and not otherwise" (named "~ deals 3 damage to each creature.") [Nothing]

  -- CR 611.2, CR 603.7, CR 610.3: each read one way and worded the same.
  Spec.it s "reads how long an effect lasts and what is done later" $
    Foldable.for_
      [ "When ~ enters, exile target nonland permanent an opponent controls until ~ leaves the battlefield.",
        "When ~ leaves the battlefield, return the exiled card to the battlefield under its owner's control.",
        "Creatures your opponents control get -1/-0 until your next turn.",
        "{2}, {T}: Target creature gets +2/-2 for as long as ~ remains tapped.",
        "{2}{G}, {T}: Target Elf creature gets +2/+2 and has trample for as long as ~ remains tapped.",
        "When ~ enters, another target permanent gains indestructible for as long as you control ~.",
        "{T}: Tap target land. It doesn't untap during its controller's untap step for as long as ~ remains tapped.",
        "When ~ enters, target creature can't block for as long as you control ~.",
        "You gain 1 life. Draw a card at the beginning of the next turn's upkeep.",
        "Whenever ~ blocks a creature, destroy that creature at end of combat.",
        "When ~ dies, return it to its owner's hand at the beginning of the next end step.",
        "When ~ dies, return it to the battlefield tapped under its owner's control with a +1/+1 counter on it.",
        "When ~ enters, exile another target permanent. Return that card to the battlefield under its owner's control at the beginning of the next end step.",
        "Exile target creature. At the beginning of the next end step, return that card to the battlefield under its owner's control with a +1/+1 counter on it.",
        "Exile target creature you control, then return it to the battlefield under its owner's control.",
        "Create a 7/1 red Elemental creature token with trample and haste. Exile it at the beginning of the next end step.",
        "Create three 3/1 red Elemental creature tokens with haste. Exile them at the beginning of the next end step.",
        "Whenever ~ attacks, create a 1/1 red Warrior creature token that's tapped and attacking. Sacrifice it at end of combat.",
        "You may return target creature card from your graveyard to the battlefield. It gains haste. Exile it at the beginning of the next end step.",
        "At end of combat, if ~ attacked or blocked this combat, remove a +1/+0 counter from it."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)})

  -- A sentence that speaks of what an optional or paid instruction made is a
  -- part of it, and one that does not is not.
  Spec.it s "reads what is done with what a choice made as part of the choice" $ do
    let sizes text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          x <- Foldable.toList (Modal.modes m)
          [fmap (Foldable.length . Clause.effects) (Foldable.toList (Mode.clauses x))]
    Spec.assertEqWith s "spoken of" (sizes "You may create a Treasure token. Sacrifice it at the beginning of the next end step.") [[2]]
    Spec.assertEqWith s "not spoken of" (sizes "You may create a Treasure token. Draw a card at the beginning of the next turn's upkeep.") [[1, 1]]
    Spec.assertEqWith s "spoken of, once paid for" (sizes "You may pay {R}. If you do, create a Treasure token. Sacrifice it at the beginning of the next end step.") [[2]]

  Spec.it s "reads no delay or return that would be another" $
    Foldable.for_
      [ -- Both may be meant, or the second alone.
        "You gain 1 life and draw a card at the beginning of the next end step.",
        -- Chosen now, where the ability would choose it then.
        "Destroy target creature at the beginning of the next end step.",
        -- Nothing was exiled.
        "Return that card to the battlefield under its owner's control.",
        "{T}: Return the exiled card to the battlefield under its owner's control.",
        -- What a target gains with no duration.
        "Target creature gains haste."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  Spec.it s "reads nothing where words would be taken for others" $ do
    Foldable.for_
      [ -- One of those counted, not the source.
        "Whenever ~ attacks, for each creature you control, put a +1/+1 counter on it.",
        -- Dealt so many times, not once of as much.
        "For each creature you control, ~ deals 1 damage to any target.",
        -- One besides the creature just sacrificed, not besides the source.
        "Whenever ~ attacks, each opponent sacrifices another creature of their choice.",
        -- Each opponent, not whose turn it is.
        "At the beginning of each player's upkeep, each opponent loses 2 life unless they pay {1}.",
        -- No creature that died before it.
        "Destroy target creature. If another creature died this turn, draw a card.",
        -- Nothing was voted for, or revealed.
        "You gain 3 life for each harvest vote.",
        "For each nonland card revealed this way, draw a card."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])
    -- CR 603.4: once, as the ability's own.
    let intervening = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack "whenever ~ attacks, if you're the monarch, draw a card.")
          [Maybe.isJust (TriggeredAbility.intervening t)]
    Spec.assertEqWith s "an intervening condition" intervening [True]

  -- Whom an event befell is no "other" player.
  Spec.it s "reads the other players as those an event did not befall" $ do
    let drawers text = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack text)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          Effect.Draw d <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses m)
          [Draw.player d]
    Spec.assertEqWith s "than that player" (drawers "whenever a player casts a spell, each other player draws a card.") [PlayerRef.EachPlayerExcept (SlotName.MkSlotName (Text.pack "thatPlayer"))]
    Spec.assertEqWith s "than you" (drawers "whenever ~ attacks, each other player draws a card.") [PlayerRef.Relative PlayerRelation.AnotherPlayer]

  -- The creature dealt damage, not the one that dealt it.
  Spec.it s "reads that creature as the one dealt damage" $ do
    let refs = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack "whenever ~ deals combat damage to a creature, destroy that creature.")
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          Effect.Destroy d <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses m)
          [Destroy.ref d]
    Spec.assertEq s refs [ObjectRef.InSlot Target.becameSlot]

  -- CR 701.20a: a hand shown and what is chosen from it, by whom the words say.
  Spec.it s "reads a hand revealed or looked at, and a card chosen from it" $ do
    Foldable.for_
      [ "Target opponent reveals their hand. You choose a noncreature, nonland card from it. That player discards that card.",
        "Target player reveals their hand. You choose a nonland card from it with mana value 3 or less. That player discards that card.",
        "Target player reveals their hand, then you choose two cards from it. That player discards those cards.",
        "Target opponent reveals their hand. You choose a card from it. Exile that card.",
        "Look at target player's hand and choose up to two cards from it. That player discards those cards.",
        "Target opponent reveals their hand. You may choose a nonland card from it. If you do, that player discards that card. If you don't, that player discards two cards.",
        "Look at target player's hand. You may choose a card from it. If you do, that player discards that card, then draws a card.",
        "Target opponent reveals their hand. You choose a nonland card from that player's graveyard or hand and exile it.",
        "Target player reveals X cards from their hand. You choose one of them. That player discards that card.",
        "Target player reveals a number of cards from their hand equal to the number of Swamps you control. You choose one of them. That player discards that card.",
        "Target player reveals their hand and discards all nonland cards.",
        "Each player discards their hand, then draws seven cards.",
        "Each player may discard their hand and draw seven cards.",
        "Discard all the cards in your hand, then draw that many cards.",
        "Each player discards all the cards in their hand, then draws that many cards.",
        "Target opponent exiles two cards from their hand.",
        "Shuffle your hand and graveyard into your library, then draw seven cards.",
        "Target player reveals a card at random from their hand, then loses life equal to that card's mana value.",
        "Target opponent reveals a card at random from their hand. Target creature gets +X/+X until end of turn, where X is the revealed card's mana value.",
        "Counter target instant or sorcery spell. Search its controller's graveyard, hand, and library for all cards with the same name as that spell and exile them. Then that player shuffles.",
        "Exile target creature or planeswalker. Search its controller's graveyard, hand, and library for any number of cards with the same name as that permanent and exile them. That player shuffles, then draws a card for each card exiled from their hand this way."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ "When ~ enters, target opponent reveals their hand. You choose a nonland card from it and exile that card until ~ leaves the battlefield.",
        "Your opponents play with their hands revealed.",
        "Players play with their hands revealed."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    Foldable.for_
      [ -- No hand is known.
        "You choose a nonland card from it. That player discards that card.",
        "Target player discards that card.",
        -- The card is in no hand of yours.
        "Target opponent reveals their hand. You may choose a nonland card from it. If you do, you discard that card.",
        -- The words of a choice you may decline.
        "Target opponent reveals their hand. You choose a nonland card from it. If you do, that player discards that card.",
        -- Each has a hand of their own.
        "Each opponent reveals their hand. You choose a nonland card from it. That player discards that card.",
        "Each player reveals a card at random from their hand. You gain life equal to that card's mana value.",
        -- Only some of it is.
        "Target player reveals X cards from their hand. You choose a card from it. That player discards that card."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 701.30, CR 705, CR 706.
  Spec.it s "reads what chance decides" $ do
    Foldable.for_
      [ "Clash with an opponent. If you win, draw a card.",
        "Flip a coin. If you win the flip, draw a card. If you lose the flip, target creature gets -1/-1 until end of turn.",
        "Flip a coin until you lose a flip. Draw a card for each flip you won.",
        "Flip three coins. For each flip you win, create a 1/1 red Goblin creature token.",
        "Roll a d20. You gain life equal to the result.",
        "Roll a d6. Target creature gets +X/+0 until end of turn, where X is the result.",
        "Roll a d6. If the result is 3 or less, draw a card.",
        "Roll two d8 and choose one result. Draw cards equal to that result. You gain life equal to the other result.",
        "Whenever you roll a 6, draw a card.",
        "Whenever you roll a 4 or higher, draw a card.",
        "Whenever you roll a natural 20, draw a card.",
        "Whenever you roll one or more dice, draw a card.",
        "Whenever you win a coin flip, draw a card.",
        "Whenever a player wins a coin flip, draw a card.",
        "Roll a d20.\n1\8212\&9 | You gain 2 life.\n10\8212\&19 | You gain 2 life. Draw a card.\n20 | You may draw three cards."
      ]
      (inWording Scope.empty)
    Foldable.for_
      ["If you win the flip, draw a card.", "If you win, draw a card.", "Clash with an opponent. If you win the flip, draw a card.", "Draw cards equal to the result.", "1\8212\&9 | Draw a card.", "Flip a coin at the beginning of the next end step. If you lose the flip, draw a card."]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])

  -- CR 707, with what a copy is instead (CR 707.9).
  Spec.it s "reads what is copied and what the copy is instead" $ do
    let creature = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
    Foldable.for_
      [ "~ becomes a copy of target creature until end of turn.",
        "Until end of turn, target artifact you control becomes a copy of another target artifact, except it's an artifact in addition to its other types.",
        "{1}{U}{B}: Exile target creature card from a graveyard. ~ becomes a copy of that card, except it has this ability.",
        "{2}: ~ becomes a copy of target creature card in your graveyard, except it has flying and this ability.",
        "Whenever another creature dies, you may have ~ become a copy of that creature, except its name is ~, it's legendary in addition to its other types, and it has this ability.",
        "Create a token that's a copy of target creature you control, except it isn't legendary and it has haste.",
        "Create a tapped and attacking token that's a copy of target creature you control.",
        "Create a token that's a copy of target creature, except it's a 1/1 Soldier in addition to its other types.",
        "Create a token that's a copy of target creature, except it's an artifact.",
        "Create a token that's a copy of target creature, except it isn't legendary.",
        "Create a token that's a copy of target creature, except it has no mana cost.",
        "Create a token that's a copy of target creature, except it has \"{T}: Draw a card.\"",
        "Create two tokens that are copies of target creature, except they're 2/2 and they aren't legendary.",
        "Create a token that's a copy of the exiled card.",
        "Create a token that's a copy of a card exiled with ~.",
        "{2}, Exile a creature card from your graveyard: Create a token that's a copy of the exiled card.",
        "Copy target instant or sorcery spell you control. You may choose new targets for the copy.",
        "Copy target instant or sorcery spell twice. You may choose new targets for the copies.",
        "Whenever you cast an instant or sorcery spell, copy that spell. You may choose new targets for the copy.",
        "Whenever you cast an artifact spell, copy it, except the copy isn't legendary.",
        "Copy target activated or triggered ability you control. You may choose new targets for the copy.",
        "Copy target triggered ability you control from an artifact source.",
        "Destroy target noncreature permanent. Then that permanent's controller may copy ~ and may choose new targets for the copy.",
        "Exile target instant or sorcery card from your graveyard. Copy it. You may cast the copy without paying its mana cost.",
        "Exile target instant or sorcery card from your graveyard and copy it. You may cast the copy.",
        "Copy the exiled card. You may cast the copy without paying its mana cost."
      ]
      (inWording creature)
    inWording Scope.empty "When you next cast an instant or sorcery spell with mana value 3 or less this turn, copy that spell."
    inWording Scope.empty "When you next cast an instant or sorcery spell this turn, copy that spell. You may choose new targets for the copy."
    Foldable.for_
      [ "You may have ~ enter tapped as a copy of any creature on the battlefield.",
        "You may have ~ enter as a copy of any creature on the battlefield, except it's an artifact in addition to its other types.",
        "You may have ~ enter as a copy of any creature an opponent controls on the battlefield, except it's a Vehicle artifact with crew 3.",
        "You may have ~ enter as a copy of any creature card in a graveyard."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ -- It is of what nothing was exiled in, or nothing was copied.
        "You may cast the copy without paying its mana cost.",
        "Copy that card. You may cast the copy.",
        "~ becomes a copy of that card.",
        "Create a token that's a copy of them.",
        "When you next cast an instant or sorcery spell, copy that spell."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty (Text.toLower (Text.pack text))) [])
    -- CR 201.5a: the name in a quoted ability is the object granting it.
    let naming = "~ becomes a copy of target creature, except it has \"{T}: Destroy ^.\""
    Spec.assertEqWith s naming (fmap (Ability.render (Text.pack Reference.granter) Scope.empty) (Ability.parse Scope.empty (Text.toLower (Text.pack naming)))) [[Text.replace (Text.pack "~") (Text.pack Reference.granter) (Text.pack naming)]]

  -- What "it" and "that card" are, around the copying.
  Spec.it s "reads \"it\" as what is copied before and what is a copy after" $ do
    let instructed text = do
          let source = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
              modal a = case a of
                Ability.Spell m -> [m]
                Ability.Triggered x -> [TriggeredAbility.modal x]
                _ -> []
          m <- Ability.parse source (Text.toLower (Text.pack text)) >>= modal
          Foldable.concatMap (Foldable.toList . Clause.effects) (Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m))
        named slot = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack slot))
        originals text = Foldable.concatMap (\e -> case e of Effect.BecomeCopy c -> [BecomeCopy.original c]; Effect.CreateCopy c -> [CreateCopy.original c]; _ -> []) (instructed text)
        counters text = Foldable.concatMap (\e -> case e of Effect.PutCounters c -> [PutCounters.ref c]; _ -> []) (instructed text)
    Spec.assertEqWith s "the Dragon" (originals "Whenever another Dragon you control enters, you may have ~ become a copy of it until end of turn.") [CopyOriginal.OfObject (named "became")]
    Spec.assertEqWith s "a creature that died" (originals "Whenever another creature dies, ~ becomes a copy of it.") [CopyOriginal.OfObject (named "thatDepartedPermanent")]
    Spec.assertEqWith s "the source" (counters "~ becomes a copy of target creature until end of turn. Put a +1/+1 counter on it.") [named "self"]
    -- CR 400.7: the card as it is in exile, but the permanent as it last was.
    Spec.assertEqWith s "a card exiled" (originals "Exile target creature card from a graveyard. Create a token that's a copy of it.") [CopyOriginal.OfObject (named "exiled")]
    Spec.assertEqWith s "a permanent exiled" (originals "Exile target creature. Create a token that's a copy of it.") [CopyOriginal.OfObject (named "target")]

  -- "When you cast this spell, copy it" is no part of what the spell does.
  Spec.it s "reads a spell's own cast trigger apart from the spell" $ do
    let sorcery = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack "When you cast this spell, if a creature died this turn, copy it.\nDraw a card.")) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Sorcery) []) Nothing Nothing Map.empty
    Spec.assertEqWith s "passages" (Foldable.length (Oracle.passages sorcery)) 2

  -- CR 608.2d: nothing is targeted, and the pick is an effect of its own only
  -- where later words name what was picked.
  Spec.it s "reads a permanent picked as an instruction is carried out" $ do
    Foldable.for_
      [ "Return a land you control to its owner's hand.",
        "Return another creature you control to its owner's hand.",
        "Return two creatures you control to their owner's hand.",
        "Return up to two lands you control to their owner's hand.",
        "Return any number of Plains you control to their owner's hand. You gain 1 life for each Plains returned this way.",
        "Exile a land you control.",
        "Exile any number of creatures you control until ~ leaves the battlefield.",
        "Untap a creature you control.",
        "Put a +1/+1 counter on a creature you control.",
        "Put a +1/+1 counter on a creature you control. It gains double strike until end of turn.",
        "Tap any number of untapped creatures you control. You gain 4 life for each creature tapped this way.",
        "Tap any number of untapped creatures you control. You gain that much life."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let effects text = do
          Ability.Spell m <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          pure (Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m))
        picks text = do
          Effect.ChoosePermanents c <- Foldable.concat (effects text)
          pure (ChoosePermanents.act c)
    Spec.assertEqWith s "unnamed after" (picks "Put a +1/+1 counter on a creature you control.") []
    Spec.assertEqWith s "named after" (picks "Put a +1/+1 counter on a creature you control. It gains double strike until end of turn.") [Just (PickedAct.PutCounter CounterKind.PlusOnePlusOne)]
    Spec.assertEqWith s "moved, which is another object" (effects "~ gains haste until end of turn. Exile a land you control. It gains flying until end of turn.") []

  -- CR 608.2c, CR 608.2h: later words may ask what an instruction before them
  -- did, a permanent's qualities being those it had.
  Spec.it s "reads what was done this way" $ do
    Foldable.for_
      [ "Destroy all creatures. You gain 1 life for each creature destroyed this way.",
        "Destroy target creature. If a white creature was destroyed this way, you gain 2 life.",
        "Destroy target artifact. If that artifact is put into a graveyard this way, you gain 2 life.",
        "Destroy all lands. For each land destroyed this way, its controller creates a 1/1 white Soldier creature token.",
        "Exile any number of target creatures. For each creature exiled this way, its controller creates a 1/1 white Soldier creature token.",
        "Exile target player's graveyard. You gain 1 life for each creature card exiled this way.",
        "You may exile target card from a graveyard. If a creature card was exiled this way, you gain 2 life.",
        "Mill four cards. You gain 1 life for each land card milled this way.",
        "Mill four cards. If a land card was milled this way, you gain 2 life.",
        "Mill four cards. You gain 1 life for each creature card put into your graveyard this way.",
        "Mill four cards. Put a land card milled this way into your hand.",
        "Discard your hand. You gain 1 life for each card discarded this way.",
        "Each player discards their hand, then draws cards equal to the greatest number of cards a player discarded this way.",
        "Draw X cards. You lose life equal to the number of cards drawn this way.",
        "Each opponent sacrifices a creature of their choice. You gain 1 life for each creature sacrificed this way.",
        "Exile all white creatures. For each creature exiled this way, its controller draws a card.",
        "Exile all white creatures. For each creature exiled this way, its controller creates a 1/1 white Soldier creature token.",
        "Destroy all creatures, then return a creature card put into a graveyard this way to the battlefield under your control.",
        "Destroy all creatures. Return a creature card put into your graveyard this way to the battlefield under your control.",
        "Destroy target creature. If a creature card is put into a graveyard this way, return it to the battlefield under your control.",
        "Each player mills three cards. Exile up to two creature cards put into graveyards this way.",
        "Mill four cards. Put each creature card milled this way onto the battlefield. They gain haste.",
        "Target player discards two cards. Put up to one land card discarded this way onto the battlefield tapped under your control.",
        "Discard a card. If you discard a land card this way, put it from your graveyard onto the battlefield tapped.",
        "Each player discards a card. If you discarded a card this way, draw a card.",
        "Sacrifice a land. If you sacrifice an Island this way, you lose 3 life.",
        "Discard a card. If you discard a creature card this way, you gain life equal to that card's power.",
        "Each player discards two cards, then draws a card for each land card they discarded this way.",
        "Each player sacrifices a creature of their choice. You gain life equal to the total power of creatures you sacrificed this way.",
        "Return target creature card from your graveyard to your hand. You gain life equal to the power of the card returned this way.",
        "Look at the top four cards of your library. Put one of them into your hand and the rest into your graveyard. You gain life equal to the greatest power among creature cards put into your graveyard this way.",
        "Look at the top four cards of your library. Put one of them into your hand and the rest into your graveyard. If you put a land card into your hand this way, you gain 3 life.",
        "Target player mills two cards. If two cards that share a color were milled this way, repeat this process.",
        "Draw a card, then discard two cards at random. If two cards that share a card type are discarded this way, you gain 3 life.",
        "Mill two cards. If two cards that share all their card types were milled this way, you gain 3 life.",
        "Destroy target creature if it's white. A creature destroyed this way can't be regenerated.",
        "Exile each opponent's graveyard. When you do, choose up to one target creature card exiled this way. Create a token that's a copy of that card.",
        "Exile up to two target cards from graveyards. You gain 1 life for each creature card exiled this way.",
        "Exile all creature cards from target player's graveyard. You gain 1 life for each card exiled this way."
      ]
      (inWording Scope.empty)
    let effects text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          pure (Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m))
        kept text = do
          Effect.Destroy d <- Foldable.concat (effects text)
          pure (Destroy.permanents d)
        severally text = do
          Effect.ForEach f <- Foldable.concat (effects text)
          pure (ForEach.individually f)
        named = SlotName.MkSlotName . Text.pack
    Spec.assertEqWith s "asked of nowhere" (kept "Destroy all creatures. You gain 1 life.") [Nothing]
    Spec.assertEqWith s "destroyed" (kept "Destroy all creatures. You gain 1 life for each creature destroyed this way.") [Just (DestroyedPermanents.Destroyed (named "destroyed"))]
    -- CR 614.6: one exiled instead was destroyed, but not put into a graveyard.
    Spec.assertEqWith s "put into a graveyard" (kept "Destroy all creatures. You gain 1 life for each creature put into a graveyard this way.") [Just (DestroyedPermanents.Died (named "put"))]
    Spec.assertEqWith s "done at once" (severally "Destroy all lands. For each land destroyed this way, its controller creates a 1/1 white Soldier creature token.") [False]
    Spec.assertEqWith s "done in turn (CR 608.2f)" (severally "Destroy all lands. For each land destroyed this way, its controller draws a card.") [True]
    -- One put elsewhere instead was milled, but not put there (CR 614.6).
    let counts text = do
          Effect.GainLife g <- Foldable.concat (effects text)
          Quantity.Count n <- [PlayerQuantity.quantity g]
          pure (Count.Type.filter n)
    Spec.assertEqWith s "milled" (counts "Mill four cards. You gain 1 life for each card milled this way.") [Filter.And []]
    Spec.assertEqWith s "milled into a graveyard" (counts "Mill four cards. You gain 1 life for each card put into your graveyard this way.") [Filter.IsInZone Zone.Graveyard]
    -- What the source's own abilities exiled is another card.
    let quoting = "arget creature gains \"whenever ~ deals combat damage to a player, copy the exiled card. You may cast the copy without paying its mana cost\" until end of turn."
    Spec.assertEqWith s "exiled by the source" (Foldable.length (effects ('T' : quoting))) 1
    let copied text = do
          Effect.ModifyTarget m <- Foldable.concat (effects text)
          Modification.GainAbility (GrantedAbility.Triggered t) <- [ModifyTarget.modification m]
          Effect.OfferCast o <- Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
          pure (OfferCast.ref o)
    Spec.assertEqWith s "exiled outside the quotation" (copied ("Exile target card from a graveyard. If a creature card is exiled this way, t" <> quoting)) [Just (ObjectRef.AtGrant (ObjectRef.InSlot (named "exiled")))]
    -- CR 400.7: the cards in the graveyard, not the permanents destroyed.
    let taken text = do
          Effect.Destroy d <- Foldable.concat (effects text)
          pure (Destroy.buried d, Destroy.permanents d)
    Spec.assertEqWith s "the cards they became" (taken "Destroy all creatures, then return a creature card put into a graveyard this way to the battlefield under your control.") [(Just (named "put"), Nothing)]
    -- Whose the card was is asked only where others discarded too.
    let asked text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- Foldable.toList (Clause.condition c)
          pure (Count.Type.filter n)
    Spec.assertEqWith s "discarded by you alone" (asked "Discard a card. If you discarded a card this way, draw a card.") [Filter.And []]
    Spec.assertEqWith s "discarded by each player" (asked "Each player discards a card. If you discarded a card this way, draw a card.") [Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]
    -- The offer is made only where a card was discarded.
    Spec.assertEqWith s "offered where it was" (asked "Discard a card at random. If you discard a creature card this way, return it from your graveyard to the battlefield unless any player pays 5 life.") [Filter.HasCardType CardType.Creature]
    -- CR 608.2h: a card exiled from a graveyard had its power there.
    let measuring text = do
          Effect.GainLife g <- Foldable.concat (effects text)
          Quantity.Count n <- [PlayerQuantity.quantity g]
          pure (Count.Type.scope n)
    Spec.assertEqWith s "the power it had there" (measuring "Exile up to two target cards from graveyards. You gain life equal to the total power of cards exiled this way.") [Scope.Type.OverBound BoundReading.BeforeMove (named "exiled")]
    Spec.assertEqWith s "the mana value it has" (measuring "Exile up to two target cards from graveyards. You gain life equal to the total mana value of cards exiled this way.") [Scope.Type.OverBound BoundReading.AsBound (named "exiled")]
    -- Players draw as many at once as they controlled (CR 121.2a).
    let drawing text = do
          Effect.Draw d <- Foldable.concat (effects text)
          pure (Draw.player d)
    Spec.assertEqWith s "drawn at once" (drawing "Exile all white creatures. For each creature exiled this way, its controller draws a card.") [PlayerRef.Relative PlayerRelation.AnyPlayer]
    let regenerable text = do
          Effect.Destroy d <- Foldable.concat (effects text)
          pure (Destroy.regenerability d)
    Spec.assertEqWith s "not regenerated" (regenerable "Destroy target creature if it's white. A creature destroyed this way can't be regenerated.") [Regenerability.CantBeRegenerated]
    Spec.assertEqWith s "not what was destroyed" (regenerable "Destroy target land. A creature destroyed this way can't be regenerated.") []

  Spec.it s "reads what an object did earlier in the turn" $ do
    Foldable.for_
      [ "Destroy target creature that was dealt damage this turn.",
        "Destroy all creatures that were dealt damage this turn.",
        "Untap all creatures that attacked this turn.",
        "Destroy target creature that attacked or blocked this turn.",
        "Destroy all creatures that didn't attack this turn.",
        "Gain control of target creature that attacked you this turn.",
        "Destroy target creature that dealt damage to you this turn.",
        "Put a +1/+1 counter on each creature you control that entered this turn.",
        "Destroy target planeswalker that was activated this turn.",
        "~ deals 1 damage to any target that was dealt damage this turn.",
        "Exile target creature card from a graveyard that was put there this turn.",
        "You gain X life, where X is the number of creatures that died under your control this turn.",
        "You gain 1 life for each creature put into your graveyard from the battlefield this turn.",
        "You gain X life, where X is the number of creatures that entered the battlefield under your control this turn.",
        "Choose target creature. If that creature wasn't dealt damage this turn, you draw two cards."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ "Whenever ~ attacks, return up to one target creature that crewed it this turn to its owner's hand.",
        "Whenever ~ attacks, target creature that saddled it this turn gains flying until end of turn.",
        "At the beginning of your end step, if ~ didn't attack this turn, sacrifice it.",
        "At the beginning of your end step, if ~ was dealt damage this turn, put a +1/+1 counter on it.",
        "Whenever a creature you control deals combat damage to a player, if that creature entered this turn, draw a card.",
        "~ can't attack if it attacked during your last turn.",
        "~ has hexproof as long as you had another creature enter the battlefield under your control this turn."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)})
    let modals scope text = do
          a <- Ability.parse scope (Text.toLower (Text.pack text))
          case a of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
        clauses = Foldable.concatMap (Foldable.toList . Mode.clauses) . Modal.modes
        effects = Foldable.concatMap (Foldable.toList . Clause.effects) . clauses
        gained text = do
          Effect.GainLife g <- foldMap effects (modals Scope.empty text)
          Quantity.Count n <- [PlayerQuantity.quantity g]
          pure (Count.Type.scope n)
        inRecord scope = case scope of
          Scope.Type.InHistory _ -> True
          _ -> False
    -- What entered is counted though it has left since.
    Spec.assertEqWith s "under your control" (fmap inRecord (gained "You gain X life, where X is the number of creatures that entered the battlefield under your control this turn.")) [True]
    -- CR 603.7: asked as the delayed ability resolves, not as it is armed.
    let armed = foldMap clauses (modals Scope.empty "Choose target creature. At the beginning of the next end step, destroy that creature if it attacked this turn.")
        later = do
          Effect.ArmDelayedTrigger a <- Foldable.concatMap (Foldable.toList . Clause.effects) armed
          Just (GrantedAbility.Triggered t) <- [ArmDelayedTrigger.ability a]
          fmap (Maybe.isJust . Clause.condition) (clauses (TriggeredAbility.modal t))
    Spec.assertEqWith s "asked at once" (filter (Maybe.isJust . Clause.condition) armed) []
    Spec.assertEqWith s "asked then" later [True]
    -- The creature named last is the one the Aura enchants, which dealt it.
    let onto = do
          Effect.PutCounters c <- foldMap effects (modals Scope.empty {Scope.permanent = True, Scope.host = [Text.pack "enchanted creature"]} "Whenever a creature dealt damage by enchanted creature this turn dies, put a +1/+1 counter on that creature.")
          pure (PutCounters.ref c)
    Spec.assertEqWith s "what dealt the damage" onto [ObjectRef.InSlot Target.hostSlot]
    -- "Other" is than the token just made, not than the source.
    let exiled = do
          Effect.MoveToZone m <- foldMap effects (modals Scope.empty {Scope.permanent = True} "When ~ enters, create a 1/1 white Soldier creature token. Then exile all other tokens you control.")
          ObjectRef.EachMatching (Filter.And fs) <- [MoveToZone.ref m]
          pure (filter (\f -> f == Filter.Not Filter.IsSource || f == Filter.Not (Filter.IsBound (SlotName.MkSlotName (Text.pack "token")))) fs)
    Spec.assertEqWith s "other tokens" exiled [[Filter.Not (Filter.IsBound (SlotName.MkSlotName (Text.pack "token")))]]

  Spec.it s "reads an event watched for a turn" $ do
    Foldable.for_
      [ "Whenever a creature dies this turn, you gain 1 life.",
        "Target creature gets +2/+0 until end of turn. When that creature dies this turn, draw a card.",
        "When target creature dies this turn, return that card to the battlefield under its owner's control.",
        "Until end of turn, whenever you cast an instant or sorcery spell, copy it.",
        "Until your next turn, whenever a creature becomes tapped, destroy it.",
        "Whenever target creature deals damage this turn, you gain that much life.",
        "Target creature you control gains trample until end of turn. Whenever that creature deals combat damage to a player this turn, draw that many cards.",
        "Whenever a creature you control enters this turn, put a +1/+1 counter on it and it gains haste until end of turn.",
        "Target creature gains trample until end of turn. Whenever that creature is dealt damage this turn, draw a card."
      ]
      (inWording Scope.empty)
    let armed text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Effect.ArmDelayedTrigger a <- Foldable.toList (Clause.effects c)
          Just (GrantedAbility.Triggered t) <- [ArmDelayedTrigger.ability a]
          pure (ArmDelayedTrigger.duration a, t)
        done text = do
          (_, t) <- armed text
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
          Foldable.toList (Clause.effects c)
    -- CR 603.7b.
    Spec.assertEqWith s "for how long" (fmap fst (Foldable.concatMap armed ["Whenever a creature dies this turn, you gain 1 life.", "Until end of turn, whenever a creature dies, you gain 1 life.", "Whenever a creature dies this combat, you gain 1 life.", "Until your next turn, whenever a creature dies, you gain 1 life."])) (fmap Just [Duration.UntilEndOfTurn, Duration.UntilEndOfTurn, Duration.UntilEndOfCombat, Duration.UntilNextTurnOf (PlayerRef.Relative PlayerRelation.You)])
    -- CR 603.7c: the creature named before, and not each creature.
    let leaving = do
          (_, t) <- armed "Target creature gets +2/+0 until end of turn. When that creature dies this turn, draw a card."
          TriggerCondition.Leaves l <- [TriggeredAbility.condition t]
          pure (LeavesTrigger.permanent l)
    Spec.assertEqWith s "the one named" leaving [LeavingPermanent.Bound (SlotName.MkSlotName (Text.pack "target"))]
    -- What died is the card it became; what dealt damage is still itself.
    let moved text = do
          Effect.MoveToZone m <- done text
          pure (MoveToZone.ref m)
    Spec.assertEqWith s "the card" (moved "When target creature dies this turn, return that card to its owner's hand.") [ObjectRef.InSlot Target.becameSlot]
    Spec.assertEqWith s "itself" (moved "Whenever target creature deals damage this turn, return it to its owner's hand.") [ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))]
    -- "It" in a sentence after is not the source, but what the event befell.
    let gaining = do
          Ability.Activated a <- Ability.parse Scope.empty {Scope.permanent = True, Scope.antecedent = [Target.selfSlot]} (Text.pack "{t}: whenever a creature you control attacks this turn, put a +1/+1 counter on it. it gains trample until end of turn.")
          let inside m = Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
          Effect.ArmDelayedTrigger x <- inside (ActivatedAbility.modal a)
          Just (GrantedAbility.Triggered t) <- [ArmDelayedTrigger.ability x]
          Effect.ModifyTarget m <- inside (TriggeredAbility.modal t)
          pure (ModifyTarget.ref m)
    Spec.assertEqWith s "it gains" gaining [ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatAttackingCreature"))]
    -- Damage of any kind, by a creature, which is a permanent (CR 109.2).
    let dealer = do
          (_, t) <- armed "Whenever a creature deals damage this turn, you gain 1 life."
          TriggerCondition.DealsDamage d <- [TriggeredAbility.condition t]
          pure (DamageTrigger.actor d)
    Spec.assertEqWith s "a description" dealer [ActingPermanent.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsInZone Zone.Battlefield])]

  Spec.it s "reads how other permanents enter" $ do
    Foldable.for_
      [ "Creatures your opponents control enter tapped.",
        "Permanents enter tapped.",
        "Lands you control enter untapped.",
        "Each other creature you control enters with an additional +1/+1 counter on it.",
        "Spacecraft you control enter with two additional charge counters on them.",
        "Each other creature you control enters with X additional +1/+1 counters on it, where X is the number of creature cards in your graveyard.",
        "Each other creature you control enters with a number of additional +1/+1 counters on it equal to ~'s toughness.",
        "Creatures you control enter as a copy of ~.",
        "As long as ~ is in your graveyard, each Human creature you control enters with an additional +1/+1 counter on it.",
        "Permanents enter tapped this turn.",
        "Until your next turn, creatures your opponents control enter tapped.",
        "~ enters tapped with two charge counters on it.",
        "~ enters with your choice of a flying counter or a first strike counter on it.",
        "If at least three red mana was spent to cast ~, ~ enters with a +1/+1 counter on it.",
        "~ enters with two -1/-1 counters on it unless you've cast another red spell this turn.",
        "~ enters with two +1/+1 counters on it for each color of mana spent to cast it.",
        "If ~ was kicked, it enters with a +1/+1 counter on it and with \"Pay 3 life: Draw a card.\""
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let changes text = do
          a <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          r <- case a of Ability.Entering x -> [x]; Ability.Replacing xs -> xs; _ -> []
          ReplacementEffect.EntryR e <- [PrintedReplacement.effect r]
          pure (EntryR.matching e, EntryR.rewrite e)
        tapped = EntryRewrite.EntersTapState TapState.Tapped
        counted = EntryRewrite.WithCounters . WithCounters.one CounterKind.PlusOnePlusOne
    -- Of the others, and not of the source.
    Spec.assertEqWith s "whose" (changes "Creatures you control enter tapped.") [(Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)], tapped)]
    -- One sentence, two effects (CR 614.1c, CR 614.1d).
    Spec.assertEqWith s "both" (changes "~ enters tapped with two +1/+1 counters on it.") [(Filter.IsSource, tapped), (Filter.IsSource, counted (Quantity.Literal 2))]
    -- CR 113.6b.
    Spec.assertEqWith s "from where" (do Ability.Entering r <- Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "as long as ~ is in your graveyard, creatures you control enter tapped."); pure (PrintedReplacement.functionsFrom r)) [Set.singleton Zone.Graveyard]
    -- CR 611.2a.
    let spans text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Effect.Replace r <- Foldable.toList (Clause.effects c)
          pure (Replace.duration r)
    Spec.assertEqWith s "for how long they enter so" (Foldable.concatMap spans ["creatures enter tapped this turn.", "until your next turn, creatures enter tapped."]) [Duration.UntilEndOfTurn, Duration.UntilNextTurnOf (PlayerRef.Relative PlayerRelation.You)]
    -- The engine reads a bare power off what is entering (CR 614.12), so the
    -- source's own is a sum over the source.
    Spec.assertEqWith
      s
      "the source's power"
      (fmap snd (changes "Creatures you control enter with X additional +1/+1 counters on them, where X is ~'s power."))
      [counted (Quantity.Count (Count.members Zone.Battlefield Count.anyone Filter.IsSource) {Count.Type.aggregation = Aggregation.Total (Quantity.Measure Measure.Power)})]
    -- Even where the source was "it" before.
    Spec.assertEqWith s "its power" (Foldable.length (Ability.parse Scope.empty {Scope.permanent = True, Scope.antecedent = [Target.selfSlot]} (Text.pack "creatures you control enter with x additional +1/+1 counters on them, where x is its power."))) 0

  -- CR 701.38, CR 701.55, CR 612.2, and what each player does in turn from you.
  Spec.it s "reads votes, turns taken from you, villainous choices and changed text" $ do
    let creature = Filter.HasCardType CardType.Creature
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton creature}
        spell = Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
    Foldable.traverse_
      (inWording permanent)
      [ "While voting, you may vote an additional time.",
        "While voting, you get an additional vote.",
        "Whenever players finish voting, each opponent who voted for a choice you voted for creates a Treasure token.",
        "Whenever players finish voting, each opponent who voted for a choice you didn't vote for loses 2 life.",
        "Whenever players finish voting, you and each opponent who voted for a choice you voted for may scry 2.",
        "Whenever players finish voting, you scry X, where X is the number of opponents who voted for a choice you didn't vote for.",
        "Whenever players finish voting, you gain 1 life for each opponent who voted for a choice you voted for.",
        "When ~ enters, starting with you, each player votes for an artifact, creature, or enchantment card in your graveyard. Return each card with the most votes or tied for most votes to your hand.",
        "When ~ enters, starting with you, each player may choose an artifact or enchantment you don't control. Destroy each permanent chosen this way.",
        "Whenever ~ attacks, each opponent faces a villainous choice \8212 That player sacrifices a creature of their choice, or you draw a card.",
        "Whenever ~ deals combat damage to a player, that player faces a villainous choice \8212 They sacrifice a nontoken creature of their choice, or they lose 2 life and you draw two cards.",
        "At the beginning of your end step, draw a card. Then each opponent faces a villainous choice \8212 That player discards a card, or you may put a creature card from your hand onto the battlefield.",
        "When ~ enters, chaos ensues.",
        "When ~ enters, each player may scry 1.",
        "When ~ enters, you may have target opponent sacrifice a creature of their choice.",
        "Whenever ~ attacks, planeswalk."
      ]
    Foldable.traverse_
      (inWording spell)
      [ "Starting with you, each player votes for a nonland permanent you don't control. Exile each permanent with the most votes or tied for most votes.",
        "Starting with you, each player votes for blue, black, red, or green. Draw a card for each blue vote.",
        "Each player secretly votes for truth or lies, then those votes are revealed. You draw cards equal to the number of truth votes.",
        "Each player secretly votes for a player, then those votes are revealed. Each player draws a card for each vote they received.",
        "Each player secretly votes for another player, then those votes are revealed. For each vote you received, draw a card.",
        "Each player secretly votes for up to one creature, then those votes are revealed. If no creature got votes, each player draws a card. Otherwise, destroy each creature with the most votes or tied for most votes.",
        "Starting with you, each player may pay any amount of mana. Each player draws X cards, where X is the total amount of mana paid this way.",
        "Starting with you, each player may put a permanent card from their hand onto the battlefield. Repeat this process until no one puts a card onto the battlefield.",
        "Starting with you, each player chooses a creature. Destroy each creature chosen this way.",
        "Target opponent faces a villainous choice \8212 They discard three cards, or you may cast a spell from your hand without paying its mana cost.",
        "Change the text of target spell or permanent by replacing all instances of one color word with another.",
        "Change the text of target spell or permanent by replacing all instances of one basic land type with another.",
        "Change the text of target spell or permanent by replacing all instances of one creature type with another. The new creature type can't be Wall.",
        "Change the text of target permanent by replacing all instances of one color word with another or one basic land type with another until end of turn.",
        "Gain control of target creature. Change the text of that creature by replacing all instances of one creature type with Vampire."
      ]
    let read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
    Spec.assertEqWith s "starting with you, said after" (read_ permanent "Whenever ~ attacks, each player starting with you may pay any amount of mana. ~ gets +X/+0 until end of turn, where X is the total amount of mana paid this way.") (read_ permanent "Whenever ~ attacks, starting with you, each player may pay any amount of mana. ~ gets +X/+0 until end of turn, where X is the total amount of mana paid this way.")
    Spec.assertEqWith s "read at all" (Foldable.length (read_ permanent "Whenever ~ attacks, each player starting with you may pay any amount of mana. ~ gets +X/+0 until end of turn, where X is the total amount of mana paid this way.")) 1
    -- Whose turn it is to choose first is not said, so it is the active player's.
    Spec.assertBool s (read_ spell "Each player chooses a creature. Destroy each creature chosen this way." /= read_ spell "Starting with you, each player chooses a creature. Destroy each creature chosen this way.") "in turn order from you: read as from the active player"
    -- Each of them their own votes.
    let drawn text = do
          Ability.Spell m <- read_ spell text
          x <- Foldable.toList (Modal.modes m)
          Effect.Draw d <- foldMap (Foldable.toList . Clause.effects) (Mode.clauses x)
          [Draw.quantity d]
        received who = Quantity.VotesReceived VotesReceived.MkVotesReceived {VotesReceived.slot = SlotName.MkSlotName (Text.pack "votes"), VotesReceived.player = who}
    Spec.assertEqWith s "votes they received" (drawn "Each player secretly votes for a player, then those votes are revealed. Each player draws a card for each vote they received.") [received PlayerRef.Candidate]
    Spec.assertEqWith s "votes you received" (drawn "Each player secretly votes for a player, then those votes are revealed. For each vote you received, draw a card.") [received Reference.you]
    -- Of a vote and of its kind alone.
    Foldable.for_
      [ (permanent, "Whenever ~ attacks, each opponent who voted for a choice you voted for loses 2 life."),
        (spell, "Exile each permanent with the most votes or tied for most votes."),
        (spell, "Starting with you, each player votes for time or money. Exile each permanent with the most votes or tied for most votes."),
        (spell, "Starting with you, each player votes for time or money. For each vote you received, draw a card."),
        (spell, "Starting with you, each player votes for a creature. Return each creature with the most votes or tied for most votes to your hand."),
        (spell, "You face a villainous choice \8212 Draw a card, or you lose 2 life."),
        (spell, "Each player draws X cards, where X is the total amount of mana paid this way.")
      ]
      (\(scope, text) -> Spec.assertEqWith s text (read_ scope text) [])

  -- CR 701.53, CR 701.63, CR 701.65, CR 701.67, CR 701.72, CR 702.22b, CR
  -- 702.113.
  Spec.it s "reads the keyword actions named in few sets" $ do
    let creature = Filter.HasCardType CardType.Creature
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton creature}
        spell = Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
    Foldable.traverse_
      (inWording permanent)
      [ "When ~ enters, airbend up to one other target nonland permanent.",
        "When ~ enters, airbend any number of other target nonland permanents you control.",
        "When ~ enters, airbend up to one other target creature or spell.",
        "Whenever another creature you control becomes the target of a spell or ability, you may airbend that creature.",
        "Waterbend {4}: Draw a card, then discard a card.",
        "Waterbend {3}, {T}: Tap target creature an opponent controls.",
        "Waterbend {X}: Draw X cards.",
        "Ward\8212waterbend {4}.",
        "When ~ enters, it endures 2.",
        "Whenever another nontoken creature you control dies, ~ endures 2.",
        "Whenever ~ attacks, you lose 1 life. ~ endures 1.",
        "Whenever ~ attacks, you may pay {1}{W}. If you do, it endures 1.",
        "{X}{B}, {T}, Pay X life: ~ endures X.",
        "Whenever another nontoken creature you control enters, it endures X, where X is the number of counters on ~.",
        "When ~ enters, assimilate target creature card from an opponent's graveyard.",
        "When ~ enters, assimilate target nonartifact creature an opponent controls.",
        "Whenever ~ attacks, assimilate a creature card exiled with ~.",
        "When ~ enters, incubate 2 twice.",
        "When ~ enters, incubate 3 X times.",
        "{T}: Transform target Incubator token you control.",
        "When ~ enters, transform all Incubator tokens you control.",
        "When ~ enters, incubate 2, then transform an Incubator token you control.",
        "White creatures you control have \"Bands with other legendary creatures.\"",
        "{T}: Target creature loses all \"Bands with other\" abilities until end of turn.",
        "{T}: Target creature loses banding and all \"Bands with other\" abilities until end of turn."
      ]
    Foldable.traverse_
      (inWording spell)
      [ "Airbend target nonland permanent. Draw a card.",
        "Choose up to one target creature. Airbend all other creatures.",
        "Incubate X twice, where X is the number of lands you control.",
        "Draw three cards. Then discard a card unless you waterbend {2}.",
        "Destroy target creature or planeswalker. Awaken 4\8212{5}{B}{B}",
        "Draw two cards. Awaken 4\8212{5}{U}"
      ]
    let read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
    Spec.assertEqWith s "joined by an \"and\"" (read_ permanent "Whenever ~ attacks, you lose 1 life and ~ endures 1.") (read_ permanent "Whenever ~ attacks, you lose 1 life. ~ endures 1.")
    Spec.assertEqWith s "read at all" (Foldable.length (read_ permanent "Whenever ~ attacks, you lose 1 life and ~ endures 1.")) 1
    -- Of a spell only, and beside what it does.
    Spec.assertEqWith s "awaken alone" (read_ spell "Awaken 4\8212{5}{U}") []
    Spec.assertEqWith s "awaken on a permanent" (read_ permanent "When ~ enters, draw a card. Awaken 4\8212{5}{U}") []
    Spec.assertEqWith s "bands with other, not quoted" (read_ permanent "Bands with other legendary creatures.") []

  Spec.it s "reads the ways of describing an object that hold after any verb" $ do
    let creature = Filter.HasCardType CardType.Creature
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton creature}
        spell = Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
    Foldable.traverse_
      (inWording spell)
      [ -- What the last of a list alone has.
        "Destroy target artifact, enchantment, or creature with flying.",
        "Exile up to one target artifact or creature with power 4 or greater.",
        "Tap all artifacts and creatures without flying.",
        -- An adjective or a noun, of the noun they share.
        "Return target artifact or non-Aura enchantment card from your graveyard to your hand.",
        "Return target artifact, enchantment, or legendary card from your graveyard to your hand.",
        "Search your library for a basic, Sphere, or Locus land card, reveal it, put it into your hand, then shuffle.",
        "Destroy target tapped or blocking creature.",
        "Destroy target black or artifact creature.",
        -- Who controls several.
        "Exile any number of target creatures controlled by different players.",
        "Exile up to two target artifacts and/or enchantments controlled by different players.",
        "Exchange control of two target creatures controlled by different players.",
        -- What is left out.
        "Destroy all permanents except for artifacts and lands.",
        "Destroy all creatures and planeswalkers except for commanders.",
        "Destroy all creatures except for creatures you control with flying.",
        "Return all creatures to their owners' hands except for Merfolk, Krakens, and Serpents.",
        -- Each kind, with what is said of them all.
        "Destroy each artifact, creature, and enchantment with mana value 3 or less.",
        -- What is attached.
        "Destroy all Auras and Equipment attached to target creature.",
        "Destroy target creature with flying and all Equipment attached to that creature.",
        "Exile any number of target creatures and all Auras attached to them.",
        "Destroy target monocolored creature.",
        "You gain 3 life for each creature attacking you.",
        "Draw a card for each card you own in exile.",
        "Copy target instant spell you control with mana value 2 or less.",
        "Return target spell or permanent to its owner's hand. Draw a card.",
        "Return target spell or permanent with mana value 1 or greater to its owner's hand.",
        "Return target card with a kicker ability from your graveyard to your hand.",
        "Return target card that has an Adventure from your graveyard to your hand.",
        "Draw cards equal to the greatest power among creatures you control and creature cards in your graveyard.",
        "Each player gains control of all nontoken permanents they own.",
        "Search your library for a Plains card, an Island card, and a Swamp card, reveal those cards, put them into your hand, then shuffle."
      ]
    Foldable.traverse_
      (inWording permanent)
      [ "~ can't be blocked except by Walls and/or creatures with flying.",
        "Whenever a renowned creature you control attacks, draw a card.",
        "Whenever a creature you control with a legendary Equipment attached to it attacks, draw a card.",
        "Whenever you attack a player, target creature that's attacking that player gains first strike until end of turn.",
        "~ gets +1/+1 for each creature you control with base power or toughness 1.",
        "Whenever another creature you control with base power and toughness 1/1 enters, draw a card.",
        "Whenever you cast a spell with an odd mana value, draw a card.",
        "Auras attached to permanents you control have umbra armor.",
        "~ gets +X/+X, where X is the greatest power among other Dragons you control and Dragon cards in your graveyard."
      ]
    let count_ scope text = Foldable.length (Ability.parse scope (Text.toLower (Text.pack text)))
    -- What is said of all that a list names, or of none that is no creature.
    Spec.assertEqWith s "no creature is last" (count_ spell "Destroy target creature or artifact with flying.") 0
    -- "You control with flying" is of those left out, not of those destroyed.
    Spec.assertEqWith s "left out" (count_ spell "Destroy all creatures except for creatures you control with flying.") 1

  -- CR 601.2, CR 603.7b, CR 608.2h, CR 611.2, CR 701.6a.
  Spec.it s "reads what is so of the spells cast this turn" $ do
    let creature = Filter.HasCardType CardType.Creature
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton creature}
    Foldable.traverse_
      (\text -> inWording permanent {Scope.wanted = Just (Text.toLower (Text.pack text))} text)
      [ "Whenever ~ attacks, the next spell you cast this turn costs {1} less to cast.",
        "{T}: The next instant or sorcery spell you cast this turn costs {X} less to cast, where X is the number of Wizards you control as this ability resolves.",
        "Whenever ~ attacks, instant and sorcery spells you cast this turn cost {1} less to cast.",
        "{T}: Spells you cast this turn that are black and/or red cost {X} less to cast, where X is the amount of life you lost this turn. Activate only as a sorcery.",
        "{T}: Spells you cast from your graveyard this turn cost {2} less to cast.",
        "Whenever ~ attacks, spells you cast from exile this turn cost {X} less to cast, where X is the number of Islands you control. Draw X cards.",
        "When ~ enters, until your next turn, spells your opponents cast cost {1} more to cast.",
        "When ~ enters, target player draws two cards. Until your next turn, instant, sorcery, and planeswalker spells that player casts cost {2} less to cast.",
        "{U}, {T}: The next spell you cast this turn can't be countered.",
        "{T}: Creature spells you cast this turn can't be countered.",
        "{T}: The next sorcery spell you cast this turn can be cast as though it had flash.",
        "Whenever ~ attacks, the next instant spell and the next sorcery spell you cast this turn each have cascade.",
        "Whenever ~ attacks, the next Bird spell and the next Elf spell you cast this turn have undaunted.",
        "When ~ enters, copy the next instant or sorcery spell you cast this turn when you cast it. You may choose new targets for the copy.",
        "Creature spells you cast gain offspring {2} as you cast them.",
        "Elemental permanent spells you cast from your hand gain evoke {4} as you cast them."
      ]
    -- What spells and cards elsewhere are given (CR 109.2a, CR 109.2b).
    Foldable.traverse_
      (\text -> inWording permanent {Scope.wanted = Just (Text.toLower (Text.pack text))} text)
      [ "The first artifact spell you cast from exile each turn has cascade.",
        "The first spell you cast from anywhere other than your hand each turn costs {1} less to cast.",
        "The first creature spell you cast during each of your turns with mana value 3 or greater has cascade.",
        "Creature spells players cast have convoke.",
        "Colorless spells you cast from your hand have \"Cascade, cascade.\"",
        "Each nonland card in your graveyard without flashback has flashback. The flashback cost is equal to its mana cost.",
        "Each Goblin card you own that isn't on the battlefield has madness. The madness cost is equal to its mana cost.",
        "Each creature card in your graveyard that's an Elf and/or Druid has unearth {2}.",
        "{T}: Until end of turn, each artifact card in your graveyard gains \"Escape\8212{3}, exile two other cards from your graveyard.\""
      ]
    let read_ text = Ability.parse permanent (Text.toLower (Text.pack text))
        same name one other = do
          Spec.assertEqWith s name (read_ one) (read_ other)
          Spec.assertEqWith s (name <> ", read at all") (Foldable.length (read_ one)) 1
    same "copied as it is cast" "When ~ enters, copy the next artifact spell you cast this turn when you cast it." "When ~ enters, when you next cast an artifact spell this turn, copy that spell."
    same "have it or gain it" "Creature spells you cast gain offspring {2} as you cast them." "Creature spells you cast have offspring {2}."
    -- The spell, not the creature named since.
    same "that spell" "{T}: When you next cast a spell this turn, put X +1/+1 counters on target creature, where X is the mana value of that spell." "{T}: When you next cast a spell this turn, put a number of +1/+1 counters equal to that spell's mana value on target creature."
    -- Of one spell, and of every one.
    Spec.assertBool s (read_ "{T}: The next creature spell you cast this turn can't be countered." /= read_ "{T}: Creature spells you cast this turn can't be countered.") "the next and every one alike"

  -- CR 601.2c, CR 601.2i, CR 700.2.
  Spec.it s "reads what is so as a spell is cast" $ do
    let spell = Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
        three = " \8226 Draw a card. \8226 You gain 3 life. \8226 Each opponent loses 1 life."
        two = " \8226 Draw a card. \8226 You gain 3 life."
    Foldable.traverse_
      (\text -> inWording spell {Scope.wanted = Just (Text.toLower (Text.pack text))} text)
      [ "Return up to X target creatures to their owners' hands, where X is one plus the number of cards named ~ in all graveyards as you cast ~.",
        "~ deals X damage divided as you choose among any number of targets, where X is the number of Mountains you control as you cast ~.",
        "Distribute X +1/+1 counters among any number of target creatures you control, where X is the number of creature cards in your graveyard as you cast ~.",
        "Draw X cards, where X is the number of Islands you control as you cast ~.",
        "Draw a card for each modified creature you controlled as you cast ~.",
        "Draw X cards, where X is the greatest power among creatures you controlled as you cast ~.",
        "Choose one. If you control a Wizard as you cast ~, you may choose two instead." <> three,
        "Choose one. If there are eight or more permanent cards in your graveyard as you cast ~, choose one or more instead." <> three,
        "Choose one. If ~ was kicked, choose any number instead." <> three,
        "Choose one. If you control an artifact and an enchantment as you cast ~, you may choose both instead." <> two,
        "Choose one. If you control a commander, you may choose both instead." <> two
      ]
    let read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
    -- What a slot holds is worked out as targets are chosen, said or not, and what
    -- is done is not.
    Spec.assertEqWith s "targets" (read_ spell "~ deals X damage divided as you choose among any number of targets, where X is the number of Mountains you control as you cast ~.") (read_ spell "~ deals X damage divided as you choose among any number of targets, where X is the number of Mountains you control.")
    Spec.assertBool s (read_ spell "Draw X cards, where X is the number of Islands you control." /= read_ spell "Draw X cards, where X is the number of Islands you control as you cast ~.") "cards drawn, counted then or now"
    -- Both are of two, and two of more.
    Spec.assertEqWith s "both of three" (read_ spell ("Choose one. If you control a Wizard as you cast ~, you may choose both instead." <> three)) []
    Spec.assertEqWith s "two of two" (read_ spell ("Choose one. If you control a Wizard as you cast ~, you may choose two instead." <> two)) []
    -- A permanent's ability is not cast.
    Spec.assertEqWith s "of a permanent" (read_ spell {Scope.permanent = True} "When ~ enters, draw X cards, where X is the number of Islands you control as you cast ~.") []

  -- CR 100.2a, CR 119.7, CR 119.8, CR 702.11c, CR 702.16b, CR 702.18a, CR 732.1.
  Spec.it s "reads players with hexproof or protection, deck limits and day as a card enters" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        spell = Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
        read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
    Foldable.traverse_
      (inWording permanent)
      [ "You have hexproof.",
        "You have shroud.",
        "Players have protection from red.",
        "You have protection from each of your opponents.",
        "During your turn, you have hexproof.",
        "You have hexproof as long as you control an artifact.",
        "You and permanents you control have hexproof.",
        "You and Humans you control have hexproof.",
        "You and permanents you control have protection from multicolored.",
        "During your turn, you and ~ have hexproof.",
        "As long as ~ has a shield counter on it, you and other Heroes you control have hexproof.",
        "Creatures you control have \"You have hexproof.\"",
        "Hexproof from blue and from black",
        "Creatures you control have flying and hexproof from blue and from black.",
        "Your life total can't change.",
        "When ~ enters, if you cast it, you gain protection from everything until your next turn.",
        "When ~ enters, you gain protection from the color of your choice until end of turn.",
        "When ~ enters, target opponent draws a card. Until your next turn, you and planeswalkers you control gain protection from that player.",
        "{2}, {T}: You gain protection from everything until your next turn.",
        "A deck can have any number of cards named ~.",
        "A deck can have up to nine cards named ~.",
        "If it's neither day nor night, it becomes day as ~ enters.",
        "{T}: If it's night, it becomes day. Otherwise, it becomes night."
      ]
    Foldable.traverse_
      (inWording permanent {Scope.choices = Set.fromList [Scope.CardName, Scope.CardType]})
      [ "You have protection from the chosen card name.",
        "You and creatures you control have protection from the chosen card type."
      ]
    Foldable.traverse_
      (inWording spell)
      [ "You gain shroud until end of turn.",
        "Players gain hexproof until end of turn.",
        "You and permanents you control gain hexproof until end of turn.",
        "You and permanents you control gain hexproof from blue and from black until end of turn.",
        "You and each permanent you control gain protection from the color of your choice until end of turn.",
        "Until your next turn, your life total can't change and you gain protection from everything.",
        "Until end of turn, your life total can't change, and permanents you control gain hexproof and indestructible."
      ]
    -- A player has no other keyword of a permanent's.
    Foldable.for_
      [ "You have flying.",
        "You and creatures you control have flying.",
        "You and creatures you control have hexproof and flying.",
        "You gain flying until end of turn.",
        "You and creatures you control gain hexproof and flying until end of turn.",
        -- Which lasts for how long is left unsaid.
        "You gain hexproof."
      ]
      (\text -> Spec.assertEqWith s text (read_ permanent text) [])

  Spec.it s "reads one-off wordings about combat" $ do
    let creature = Filter.HasCardType CardType.Creature
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton creature}
        equipment = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)), Scope.host = [Text.pack "equipped creature"]}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        unread text = Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse permanent (Text.pack text))) 0
    Foldable.traverse_
      (wanting permanent)
      [ -- Rules on attacking and blocking.
        "~ can't attack a player it has already attacked this turn.",
        "Creatures with flying can't attack you or block creatures you control.",
        "If a creature you control attacks, ~ also attacks if able.",
        "If a creature with a magnet counter on it attacks, all creatures with magnet counters on them attack if able.",
        "If ~ attacks, all creatures you control attack if able.",
        "If a creature an opponent controls attacks, all creatures that opponent controls attack if able.",
        "~ gets -2/-0 as long as two or more creatures are blocking it.",
        "Players can't cast spells during combat.",
        "Your opponents can't cast spells during combat.",
        -- What a creature blocks, and what blocks it.
        "Whenever a creature blocks a black or red creature, the blocking creature gets +1/+1 until end of turn.",
        "Whenever a creature becomes blocked by a creature with lesser power, destroy the blocking creature.",
        "Whenever a creature blocks a creature with lesser power, destroy the attacking creature.",
        "Whenever ~ blocks a creature, create a 1/1 white Cat Soldier creature token with vigilance that's blocking that creature.",
        "Whenever ~ blocks a creature, you may return ~ to its owner's hand. If you do, you may put a creature card from your hand onto the battlefield blocking that creature.",
        "Whenever a creature with a magnet counter on it attacks, all creatures with magnet counters on them block that creature this turn if able.",
        "Whenever one or more creatures an opponent controls attack you and aren't blocked, that player draws three cards and gains control of ~. Untap it.",
        -- What enters attacking, and when.
        "Whenever ~ attacks, exile it. Return it to the battlefield under your control tapped and attacking at the beginning of the declare attackers step on your next turn.",
        "Whenever you cast a spell that targets one or more creatures, those creatures gain flying until end of turn.",
        "At the beginning of each player's end step, if no creatures attacked this turn, that player sacrifices a creature of their choice that they controlled since the beginning of the turn.",
        "{T}: Put ~ and each creature it's blocking on top of their owners' libraries, then those players shuffle.",
        "{T}: Put ~ and target creature on top of their owners' libraries, then those players shuffle their libraries.",
        "{3}: ~ must be blocked each combat this turn if able."
      ]
    wanting equipment "Equipped creature has first strike as long as it's blocking or blocked by a Goblin or Orc."
    Foldable.traverse_
      (wanting Scope.empty)
      [ "Create a 1/1 green Saproling creature token that's blocking target creature attacking you. Draw a card.",
        "For each opponent, create two 3/3 blue and red Elemental creature tokens with flying that attack that opponent this turn if able. They gain haste until end of turn.",
        "For each opponent, create a 2/2 black Zombie creature token that attacks that player each combat if able.",
        "For each opponent, you create a 3/3 black Dalek artifact creature token with menace that attacks that opponent this turn if able. Those tokens gain haste. Sacrifice them at the beginning of the next end step.",
        "Target opponent sacrifices a creature of their choice that attacked or blocked this turn. If you control a Gideon planeswalker, that player sacrifices two of those creatures of their choice instead.",
        "Choose target creature. If it's attacking, it can't be blocked this turn. If it's blocking, prevent all combat damage that would be dealt this combat by it and each creature it's blocking.",
        "Roll a d20 for each player being attacked and ignore all but the highest roll."
      ]
    -- Which of the two the words after are of is which of them the event asks of.
    let blocks text = do
          Ability.Triggered t <- Ability.parse permanent (Text.toLower (Text.pack text))
          TriggerCondition.Blocks b <- [TriggeredAbility.condition t]
          pure (BlockTrigger.role b, BlockTrigger.frame b)
    Spec.assertEqWith s "of the blocker" (blocks "Whenever a creature becomes blocked by a creature with lesser power, destroy the blocking creature.") [(BlockRole.Attacker, PairwiseFrame.Counterpart)]
    Spec.assertEqWith s "of the attacker" (blocks "Whenever a creature blocks a creature with lesser power, destroy the attacking creature.") [(BlockRole.Blocker, PairwiseFrame.Counterpart)]
    -- CR 508.1d: whose creatures they are, where the words say.
    let following text = do
          Ability.Static x <- Ability.parse permanent (Text.toLower (Text.pack text))
          q <- RuleAbilities.attackRequirements (Static.rules x)
          pure (AttackRequirement.ifAttackingAmong q)
    Spec.assertEqWith s "its own controller's" (following "If a creature you control attacks, ~ also attacks if able.") [CandidateScope.SameController]
    Spec.assertEqWith s "anyone's" (following "If a creature with a magnet counter on it attacks, all creatures with magnet counters on them attack if able.") [CandidateScope.EveryCandidate]
    -- No opponent is named for "that opponent" to be.
    unread "if a creature you control attacks, all creatures that opponent controls attack if able."
    unread "create a 2/2 black zombie creature token that attacks that player each combat if able."
    -- The words say of one token what they say of several.
    unread "for each opponent, create two 2/2 black zombie creature tokens that attacks that player each combat if able."

  Spec.it s "reads one-off wordings of how permanents enter" $ do
    Foldable.for_
      [ "~ enters tapped and doesn't untap during your untap step.",
        "~ enters with your choice of two different counters on it from among menace, deathtouch, and lifelink.",
        "~ enters with a number of stun counters on it equal to three minus X. If X is 2 or less, it enters tapped.",
        "~ enters with two +1/+1 counters on it unless two or more colors of mana were spent to cast it.",
        "If at least three mana of the same color was spent to cast ~, ~ enters with a +1/+1 counter on it.",
        "~ enters tapped unless it's your first, second, or third turn of the game.",
        "As ~ enters, you may reveal a Dragon card from your hand. If you do or if you control a Dragon, ~ enters with a +1/+1 counter on it.",
        "As ~ enters, you may reveal a Soldier card from your hand. ~ enters tapped unless you revealed a Soldier card this way or you control a Soldier.",
        "Each creature you control enters with an additional +1/+1 counter on it for each mana from an artifact source spent to cast it.",
        "Other creatures you control enter with an additional +1/+1 counter on them for each mana from a Treasure spent to cast them.",
        "Each creature you control that has an Adventure enters with an additional +1/+1 counter on it.",
        "Each nontoken creature you control that wasn't cast from your hand enters with two additional +1/+1 counters on it.",
        "Each other Vehicle and creature you control enters with an additional +1/+1 counter on it if its mana value is 4 or less. Otherwise, it enters with three additional +1/+1 counters on it.",
        "Each other creature you control enters with a number of additional +1/+1 counters on it equal to ~'s power and as a Mutant in addition to its other types.",
        "Creatures played by your opponents enter tapped.",
        "If a creature you control would enter while you control an attacking creature, instead it enters tapped and attacking.",
        "You may have ~ enter as a copy of any creature on the battlefield, except it enters with X additional +1/+1 counters on it.",
        "You may have ~ enter as a copy of any creature on the battlefield, except it enters with a shield counter on it if you control that creature.",
        "You may have ~ enter as a copy of a creature or planeswalker you control, except it enters with an additional +1/+1 counter on it if it's a creature, it enters with an additional loyalty counter on it if it's a planeswalker, and it isn't legendary.",
        "Whenever you cast a creature spell, if {S} of any of that spell's colors was spent to cast it, that creature enters with an additional +1/+1 counter on it.",
        "{T}: Add one mana of any color. If that mana is spent to cast a non-Human creature spell, that creature enters with an additional +1/+1 counter on it.",
        "{T}: Until end of turn, you may cast creature spells from your graveyard by foraging in addition to paying their other costs."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.announced = True, Scope.known = Scope.Announced})
    Foldable.for_
      [ "Return target creature card from your graveyard to the battlefield. If a Hero enters this way, it enters with two additional +1/+1 counters on it.",
        "Return target permanent card from your graveyard to the battlefield. It enters with an additional +1/+1 counter on it if it's a creature.",
        "Return target permanent card from your graveyard to the battlefield. If a land enters this way, it enters tapped.",
        "You may put a creature card from your hand onto the battlefield. It enters with X additional +1/+1 counters on it if it's a creature, where X is the number of lands you control.",
        "Create a token that's a copy of target creature you control, except it enters with an additional +1/+1 counter on it."
      ]
      (inWording Scope.empty)
    -- Said another way first.
    let sought scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
    Foldable.for_
      [ "~ enters with X +1/+1 counters on it. If X is 5 or more, it enters with an additional X +1/+1 counters on it.",
        "Each other Angel you control enters with an additional +1/+1 counter on it for each Angel you already control.",
        "{T}: Add one mana of any color. If this mana is spent to cast a creature spell, that creature enters with an additional +1/+1 counter on it."
      ]
      (sought Scope.empty {Scope.permanent = True, Scope.announced = True, Scope.known = Scope.Announced})
    sought Scope.empty "Exile target permanent you control. Return that card to the battlefield under its owner's control at the beginning of the next end step. If it enters as a creature, it enters with an additional +1/+1 counter on it."
    let entries text = do
          a <- Ability.parse Scope.empty {Scope.permanent = True, Scope.announced = True, Scope.known = Scope.Announced} (Text.toLower (Text.pack text))
          r <- case a of Ability.Entering y -> [y]; Ability.Replacing ys -> ys; _ -> []
          ReplacementEffect.EntryR e <- [PrintedReplacement.effect r]
          pure (PrintedReplacement.condition r, EntryR.matching e, EntryR.rewrite e)
        counted = EntryRewrite.WithCounters . WithCounters.one CounterKind.PlusOnePlusOne
        compared q comparison = Condition.Compares . Compares.MkCompares q comparison . Quantity.Literal
        x = Quantity.InSlot Target.xSlot
        valued comparison = Filter.Measures . Measures.MkMeasures Measure.ManaValue comparison . Operand.Literal
        yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
    -- Two effects, the second alone on a condition (CR 614.1c).
    Spec.assertEqWith
      s
      "twice"
      (entries "~ enters with X +1/+1 counters on it. If X is 5 or more, it enters with an additional X +1/+1 counters on it.")
      [(Nothing, Filter.IsSource, counted x), (Just (compared x Comparison.AtLeast 5), Filter.IsSource, counted x)]
    -- Every entrant is one or the other.
    Spec.assertEqWith
      s
      "by mana value"
      (entries "Each creature you control enters with an additional +1/+1 counter on it if its mana value is 4 or less. Otherwise, it enters with three additional +1/+1 counters on it.")
      (fmap (\(c, n, k) -> (Nothing, Filter.And [Filter.HasCardType CardType.Creature, yours, valued c n], counted (Quantity.Literal k))) [(Comparison.AtMost, 4, 1), (Comparison.AtLeast, 5, 3)])
    -- CR 107.1b: no fewer than none.
    Spec.assertEqWith
      s
      "three minus X"
      (take 1 (entries "~ enters with a number of +1/+1 counters on it equal to three minus X. If X is 2 or less, it enters tapped."))
      [(Nothing, Filter.IsSource, counted (Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 3) (Quantity.Arithmetic (Arithmetic.Negate x))))))))]
    Spec.assertEqWith s "one card revealed" (Foldable.length (entries "As ~ enters, you may reveal a Dragon card from your hand. ~ enters tapped unless you revealed a Soldier card this way or you control a Soldier.")) 0
    Spec.assertEqWith s "fewer than there are" (Foldable.length (entries "~ enters with your choice of two different counters on it from among menace and lifelink.")) 0
    -- "That creature" is no other spell.
    Spec.assertEqWith s "a creature spell alone" (Foldable.length (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "{t}: add one mana of any color. if that mana is spent to cast an artifact spell, that creature enters with an additional +1/+1 counter on it."))) 0

  Spec.it s "reads how often abilities trigger" $ do
    Foldable.for_
      [ "If a creature entering causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.",
        "If a legendary permanent or an artifact entering or leaving the battlefield causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.",
        "If a creature you control dealing combat damage to a player causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.",
        "If you casting or copying an instant or sorcery spell causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.",
        "If you gaining life causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.",
        "If a triggered ability of another Wizard you control triggers, that ability triggers an additional time.",
        "If a triggered ability of a Shaman or another Wizard you control triggers, that ability triggers an additional time.",
        "If a triggered ability of another Shrine you control triggers while you control six or more Shrines, that ability triggers an additional time.",
        "As long as it's your turn, if a triggered ability of a creature you control triggers, that ability triggers an additional time.",
        "Creatures entering or dying don't cause abilities to trigger.",
        "Permanents entering don't cause abilities of permanents your opponents control to trigger."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let ruled text = do
          a <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          fmap (\r -> (PlayerStaticAbility.scope r, PlayerStaticAbility.effect r)) (Maybe.fromMaybe [] (Ability.ruled a))
        yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
        placed = Filter.IsInZone Zone.Battlefield
        caused relation bearers triggering move = (PlayerScope.Related relation, PlayerEffect.EntriesTrigger EntriesTrigger.MkEntriesTrigger {EntriesTrigger.entrants = Filter.HasCardType CardType.Creature, EntriesTrigger.bearers = bearers, EntriesTrigger.move = move, EntriesTrigger.triggering = triggering, EntriesTrigger.tapping = Nothing})
    -- Two rules of one sentence, for everyone.
    Spec.assertEqWith s "none" (ruled "Creatures entering or dying don't cause abilities to trigger.") (fmap (caused PlayerRelation.AnyPlayer (Filter.And []) EntryTriggering.NoTrigger) [TriggeringMove.Entering, TriggeringMove.Dying])
    -- CR 109.5: "you" in a rule for each opponent is that opponent.
    Spec.assertEqWith s "theirs" (ruled "Creatures entering don't cause abilities of permanents your opponents control to trigger.") [caused PlayerRelation.Opponent (Filter.And [placed, yours]) EntryTriggering.NoTrigger TriggeringMove.Entering]
    -- CR 603.2d.
    Spec.assertEqWith s "again" (ruled "If a creature dying causes a triggered ability of a permanent you control to trigger, that ability triggers an additional time.") [caused PlayerRelation.You (Filter.And [placed, yours]) EntryTriggering.AnAdditionalTime TriggeringMove.Dying]
    -- Whose they are is whom the rule is for.
    Spec.assertEqWith s "of a kind" (ruled "If a triggered ability of a Shaman you control triggers, that ability triggers an additional time.") [(PlayerScope.Related PlayerRelation.You, PlayerEffect.BearersTrigger BearersTrigger.MkBearersTrigger {BearersTrigger.bearers = Filter.And [placed, Filter.HasSubtype (Subtype.Listed ListedSubtype.Shaman)], BearersTrigger.abilities = Nothing, BearersTrigger.triggering = EntryTriggering.AnAdditionalTime})]
    Spec.assertEqWith s "of anyone's" (Foldable.length (ruled "If a triggered ability of a creature triggers, that ability triggers an additional time.")) 0

  Spec.it s "reads keywords given to spells and to cards outside the battlefield" $ do
    Foldable.for_
      [ "Creature spells you cast have convoke.",
        "Spells you cast with mana value 6 or greater have cascade.",
        "Enchantment spells you cast from your hand have cascade.",
        "Colorless spells you cast from your hand with mana value 7 or greater have cascade.",
        "The first nonlegendary artifact spell you cast each turn has casualty 2.",
        "Each instant and sorcery spell you cast has replicate. The replicate cost is equal to its mana cost.",
        "Merfolk and Druid cards in your graveyard have retrace.",
        "Artifact cards and red creature cards in your hand have warp {2}.",
        "Each creature card in your graveyard has scavenge. The scavenge cost is equal to its mana cost.",
        "During your turn, each instant and sorcery card in your graveyard has flashback. The flashback cost is equal to its mana cost.",
        "Each enchantment card in your graveyard has escape. The escape cost is equal to its mana cost plus exile three other cards from your graveyard.",
        "Each enchantment card in your hand has miracle. Its miracle cost is equal to its mana cost reduced by {4}.",
        "Each outlaw creature card in your graveyard has encore {X}, where X is its mana value.",
        "Each instant and sorcery card in your graveyard that's exactly two colors has jump-start.",
        "{T}: The next noncreature spell you cast this turn has cascade.",
        "When ~ enters, target instant or sorcery card in your graveyard gains flashback until end of turn. The flashback cost is equal to its mana cost.",
        "{T}: Each instant and sorcery card in your graveyard gains flashback until end of turn. The flashback cost is equal to its mana cost."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let given text = do
          Ability.Static x <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          a <- Static.changes x
          fmap ((,) (StaticAbility.affected a)) (Foldable.toList (StaticAbility.modifications a))
        elsewhere fs = Affected.MatchingOffBattlefield (Filter.And fs) Nothing Nothing
        controlled = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
        owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
        creature = Filter.HasCardType CardType.Creature
    -- CR 707.10: a copy isn't cast.
    Spec.assertEqWith s "cast" (given "Creature spells you cast have convoke.") [(elsewhere [Filter.WasCastFrom Nothing, controlled, creature], Modification.GainKeyword (Keyword.Convoke TapState.Tapped))]
    Spec.assertEqWith s "from hand" (given "Creature spells you cast from your hand have convoke.") [(elsewhere [controlled, creature, Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)], Modification.GainKeyword (Keyword.Convoke TapState.Tapped))]
    -- CR 109.2a: a card in the zone, which has an owner alone (CR 109.4).
    Spec.assertEqWith s "in hand" (given "Creature cards in your hand have convoke.") [(elsewhere [creature, Filter.IsInZone Zone.Hand, owned], Modification.GainKeyword (Keyword.Convoke TapState.Tapped))]
    Spec.assertEqWith s "at its cost" (given "Each creature card in your graveyard has unearth. The unearth cost is equal to its mana cost.") [(elsewhere [creature, Filter.IsInZone Zone.Graveyard, owned], Modification.GainKeywordAtManaCost CostKeyword.Unearth)]

  -- CR 122.
  Spec.it s "reads about counters by name and by the lot" $ do
    Foldable.for_
      [ "{T}: Put a hatchling counter on ~.",
        "~ enters with ten ice counters on it.",
        "When ~ has no ice counters on it, sacrifice it.",
        "When there are five or more plot counters on ~, sacrifice it.",
        "When ~ leaves the battlefield, put its counters on target creature you control.",
        "{T}: Remove all counters from target permanent.",
        "{T}: Remove all charge counters from ~.",
        "{T}: Remove up to three counters from target creature.",
        "{T}: Move a +1/+1 counter from ~ onto target creature.",
        "{T}: Move all counters from target creature onto ~.",
        "Remove a counter from ~: Draw a card.",
        "{T}: Put a +1/+1 counter and a lifelink counter on target creature.",
        "{T}: Destroy target creature with a stun counter on it.",
        "{T}: Destroy target creature with no counters on it.",
        "Creatures you control with oil counters on them get +1/+1.",
        "~ gets +1/+1 for each poison counter your opponents have.",
        "{T}: Draw a card for each experience counter you have.",
        "{T}: Put a +1/+1 counter on target creature. If it has three or more +1/+1 counters on it, draw a card."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    inWording Scope.empty "Exile ~ with three time counters on it."
    inWording Scope.empty {Scope.permanent = True} "~ enters with eight revival counters on it if you cast it."
    let done scope text = do
          Ability.Spell m <- Ability.parse scope (Text.toLower (Text.pack text))
          mode <- Foldable.toList (Modal.modes m)
          clause <- Foldable.toList (Mode.clauses mode)
          Foldable.toList (Clause.effects clause)
    -- CR 400.7: the card exiled is no longer the target.
    let exiled =
          done Scope.empty "Exile target card from your graveyard. Put a kick counter on it." >>= \e -> case e of
            Effect.MoveToZone m -> foldMap (pure . ObjectRef.InSlot) (MoveToZone.slot m)
            Effect.PutCounters p -> [PutCounters.ref p]
            _ -> []
    Spec.assertEqWith s "the card exiled" (Foldable.length exiled, Foldable.length (ListUtils.nubOrd exiled)) (2, 1)
    let moved = done Scope.empty "Move a charge counter from target artifact onto another target artifact."
        cleared = done Scope.empty "Remove all counters from target creature."
    Spec.assertEqWith s "moved" (moved >>= \e -> case e of Effect.MoveCounters m -> [(MoveCounters.from m == MoveCounters.to m, MoveCounters.kinds m)]; _ -> []) [(False, MovedKinds.Named (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "charge"))) (Quantity.Literal 1))]
    Spec.assertEqWith s "cleared" (cleared >>= \e -> case e of Effect.RemoveCountersAmong r -> [(RemoveCountersAmong.count r, RemoveCountersAmong.kind r)]; _ -> []) [(RemovalCount.All, WhichCounters.OfAnyKind)]
    -- Its last known information (CR 608.2h), and what the source became (CR 400.7).
    let died = Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "whenever another creature you control dies, if it had counters on it, put those counters on ~.")
        from = do
          Ability.Triggered t <- died
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          e <- Foldable.toList (Clause.effects clause)
          case e of Effect.PutCountersFrom p -> [PutCountersFrom.from p]; _ -> []
    Spec.assertEqWith s "as it last was" from [Oracle.Trigger.departedPermanent]
    -- CR 608.2c: what "otherwise" returns is not what the branch untaken exiled.
    Spec.assertEqWith s "otherwise" (Foldable.length (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "when ~ dies, exile it if it had a death counter on it. otherwise, return it to the battlefield under your control."))) 1

  Spec.it s "reads counters by their kinds, on several things and removed this way" $ do
    let rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        slot = SlotName.MkSlotName . Text.pack
        modals text = do
          ability <- Ability.parse permanent (Text.pack text)
          case ability of
            Ability.Spell m -> [m]
            Ability.Triggered a -> [TriggeredAbility.modal a]
            Ability.Activated a -> [ActivatedAbility.modal a]
            _ -> []
        modes text = modals text >>= Foldable.toList . Modal.modes
        effects text = modes text >>= Foldable.toList . Mode.clauses >>= Foldable.toList . Clause.effects
        conditions text = Maybe.mapMaybe Clause.condition (modes text >>= Foldable.toList . Mode.clauses)
    Foldable.traverse_
      (rare permanent)
      [ -- Counters an "if" asked about.
        "{T}: Put a landmark counter on ~. Then if there are three or more landmark counters on it, remove those counters and transform it.",
        "Whenever you gain life, put that many ribbon counters on ~. Then if there are three or more ribbon counters on ~, remove them.",
        "{T}: Put a hatchling counter on ~. Then if there are five or more hatchling counters on it, remove all of them and transform it.",
        "{T}: Put a point counter on ~. Then if it has ten or more point counters on it, remove them all and draw a card.",
        "At the beginning of your end step, if ~ doesn't have a flying counter on it, put a flying counter on it.",
        "At the beginning of your end step, if there are thirty or more counters among artifacts and creatures you control, draw a card.",
        "As long as there are four or more lore counters among Sagas you control, ~ has hexproof.",
        "As long as there are three or more different kinds of counters among creatures you control, ~ gets +2/+4.",
        -- Counters moved, put and removed.
        "{T}: Move a counter from target creature onto a second target creature.",
        "When ~ enters, move any number of +1/+1 counters from other permanents you control onto ~.",
        "When ~ enters, move all +1/+1 counters from all creatures onto it.",
        "When ~ enters, put a hexproof counter on target creature. Then move any number of counters from among creatures you control onto that creature.",
        "{X}, {T}: Put up to X +1/+0 counters on ~. This ability can't cause the total number of +1/+0 counters on ~ to be greater than seven.",
        "{T}: Put a +0/+1 counter or a +1/+0 counter on target creature.",
        "{T}: Tap up to three target creatures. Put a stun counter on one of them.",
        "{T}: Tap up to two target creatures. Put a stun counter on either of them. Then put a stun counter on either of them.",
        "{T}: Tap up to two target creatures. Put a stun counter on each of those creatures.",
        "{T}: Tap all creatures your opponents control, then put a stun counter on each of those creatures.",
        "At the beginning of your upkeep, remove a -1/-1 counter from each creature you control.",
        "{T}: Remove a counter from target nonland permanent.",
        "When ~ enters, remove a counter from a creature you control.",
        "When ~ enters, remove any number of counters from among creatures you control.",
        "{T}, Remove a counter from another permanent you control: Draw a card.",
        "{1}, Remove a quest counter from a permanent you control: Draw a card.",
        "{T}: Remove two time counters from target permanent or suspended card.",
        "{T}: Put two time counters on target permanent with a time counter on it or suspended card.",
        "{T}: Destroy target creature that has a -1/-1 counter on it.",
        "{T}: Exile any number of target creatures that have -1/-1 counters on them.",
        "{T}: Put a +1/+1 counter on target creature you control that doesn't have a +1/+1 counter on it.",
        -- A kind of counter chosen.
        "{T}: Choose a counter on target permanent or player. Give that permanent or player another counter of that kind.",
        "{2}: Choose a counter on target enchantment you control. Put another counter of that kind on it.",
        "Whenever you cast a noncreature spell, choose a counter on target permanent. Put an additional counter of that kind on that permanent.",
        "{2}: Choose a counter on target permanent or suspended card. Remove that counter from that permanent or card or put another of those counters on it.",
        "Whenever ~ attacks, choose a counter on a permanent you control. Put a counter of that kind on target permanent you control if it doesn't have a counter of that kind on it.",
        "When ~ enters, for each kind of counter on permanents you control, you may put your choice of a +1/+1 counter or a counter of that kind on ~.",
        "{2}: Choose a kind of counter on a creature you control. Put a counter of that kind on each other creature you control.",
        -- What is done for each removed.
        "{X}: Remove up to X counters from target permanent. For each counter removed this way, ~ gets +1/+0 until end of turn.",
        "At the beginning of your upkeep, remove all charge counters from ~. Add one mana of any color for each charge counter removed this way.",
        "At the beginning of your upkeep, remove all delay counters from ~. For each delay counter removed this way, you lose 1 life unless you pay {1}{W}.",
        "Remove all +1/+1 counters from ~: For each five counters removed this way, take an extra turn after this one.",
        -- What enters, and what lasts, with one.
        "When ~ enters, search your library for a creature card, put it onto the battlefield with seven charge counters on it, then shuffle.",
        "When ~ enters, search your library for a basic land card, put it onto the battlefield tapped with a stun counter on it, then shuffle.",
        "When ~ enters, put a flood counter on target land. It's an Island in addition to its other types for as long as it has a flood counter on it.",
        "When ~ enters, put a flood counter on target land. That land is an Island in addition to its other types for as long as it has a flood counter on it.",
        "When ~ enters, put a divinity counter on target creature. That creature has indestructible for as long as it has a divinity counter on it."
      ]
    rare Scope.empty "Create X 2/2 black Zombie creature tokens, where X is the total number of rad counters among players."
    rare Scope.empty "~ costs {1} less to cast for each counter among players and permanents."
    let charge = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "charge"))
        charges = Quantity.ObjectCounters charge
        removed text = Maybe.mapMaybe (\e -> case e of Effect.RemoveCounters r -> Just (RemoveCounters.kind r, RemoveCounters.quantity r); _ -> Nothing) (effects text)
        movers text = Maybe.mapMaybe (\e -> case e of Effect.MoveCounters m -> Just (MoveCounters.from m); _ -> Nothing) (effects text)
    -- As many as there are, not as many as were asked for.
    Spec.assertEqWith s "those counters" (removed "{t}: put a charge counter on ~. then if there are three or more charge counters on it, remove those counters.") [(charge, charges)]
    Spec.assertEqWith s "no counters named" (Foldable.length (Ability.parse permanent (Text.pack "{t}: untap target creature. then if it's your turn, remove those counters."))) 0
    Spec.assertEqWith s "a second target" (modes "{t}: move a counter from target creature onto a second target creature." >>= fmap TargetSlot.filter . Map.elems . Mode.targetSlots) [Nothing, Just (Filter.Not (Filter.IsBound (slot "target")))]
    Spec.assertEqWith s "no second without a first" (Foldable.length (Ability.parse permanent (Text.pack "{t}: destroy a second target creature."))) 0
    -- CR 122.5: none from the creature they move onto.
    Spec.assertEqWith s "from others" (movers "{t}: put a stun counter on target creature. then move any number of counters from among creatures you control onto that creature.") [ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Not (Filter.IsBound (slot "target"))])]
    -- Only a permanent with a counter has a kind to choose, and what has that kind
    -- gets none where the words say so.
    Spec.assertEqWith s "only where lacking" (Maybe.mapMaybe (\e -> case e of Effect.PutCounterOfEachKind c -> Just (PutCounterOfEachKind.onlyLacking c); _ -> Nothing) (effects "whenever ~ attacks, choose a counter on a permanent you control. put a counter of that kind on target permanent you control if it doesn't have a counter of that kind on it.")) [True]
    Spec.assertEqWith s "one with a counter" (Maybe.mapMaybe (\e -> case e of Effect.ChoosePermanents c -> Just (ChosenPermanents.filter (ChoosePermanents.permanents c)); _ -> Nothing) (effects "{2}: choose a kind of counter on a creature you control. put a counter of that kind on each other creature you control.")) [Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.HasCountersOfAnyKind]]
    -- CR 702.62b.
    let timed = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) CounterKind.Time
    Spec.assertEqWith s "a time counter on either" (modes "{t}: put two time counters on target permanent with a time counter on it or suspended card." >>= fmap TargetSlot.filter . Map.elems . Mode.targetSlots) [Just (Filter.Or [Filter.And [Filter.IsInZone Zone.Battlefield, timed], Filter.And [Filter.IsInZone Zone.Exile, Filter.HasKeywordFamily KeywordFamily.Suspend, timed]])]
    Spec.assertEqWith s "without one" (conditions "{t}: untap ~. then if it doesn't have a charge counter on it, draw a card.") [Condition.Compares (Compares.MkCompares charges Comparison.Exactly (Quantity.Literal 0))]
    -- Fewer than five left over count for nothing.
    Spec.assertEqWith s "each five" (Maybe.mapMaybe (\e -> case e of Effect.TakeExtraTurn x -> Just (TakeExtraTurn.count x); _ -> Nothing) (effects "remove all +1/+1 counters from ~: for each five counters removed this way, take an extra turn after this one.")) [Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.InSlot Target.removedCountersSlot) (Quantity.Literal 5)))]
    -- CR 118.12a: a payment for each.
    Spec.assertEqWith s "unless you pay for it" (Maybe.mapMaybe (\e -> case e of Effect.ForEachNumber f -> Just (Maybe.isJust (ForEachNumber.payGate f)); _ -> Nothing) (effects "at the beginning of your upkeep, remove all delay counters from ~. for each delay counter removed this way, you lose 1 life unless you pay {1}{w}.")) [True]

  Spec.it s "reads what is left of seeking, conjuring and lasting changes" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.spellbook = fmap (CardName.MkCardName . Text.pack) ["Gilded Lotus", "Golden Egg"]}
        spell = permanent {Scope.permanent = False, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Sorcery)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        parsed scope = Ability.parse scope . Text.toLower . Text.pack
        events text = do
          Ability.Triggered t <- parsed permanent text
          pure (TriggeredAbility.condition t)
        clauses text = do
          Ability.Spell modal <- parsed spell text
          mode <- Foldable.toList (Modal.modes modal)
          Foldable.toList (Mode.clauses mode)
        effects = Foldable.concatMap (Foldable.toList . Clause.effects) . clauses
        yours = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
    Foldable.traverse_
      (rare permanent)
      [ "Whenever a creature card is put into your hand from your library, conjure a duplicate of that card into your hand.",
        "Whenever a card in your graveyard is put into your hand, you gain 1 life.",
        "Whenever a creature card is put into your graveyard from your library or hand, you gain 1 life.",
        "When your opponents control no creatures, sacrifice ~.",
        "Each creature you control crews Vehicles and stations permanents as though its power were 2 greater.",
        "When ~ enters, you may forage. When you do, draw a card.",
        "At the beginning of your end step, conjure a random card from ~'s spellbook into exile face down with three egg counters on it."
      ]
    Foldable.traverse_
      (rare spell)
      [ "Seek an artifact card from among the top ten cards of your library, then shuffle.",
        "Seek two creature cards from among the top ten cards of your library.",
        "Target creature perpetually gains your choice of menace, deathtouch, or lifelink.",
        "Target creature card in your graveyard perpetually gains unearth. The unearth cost is equal to its mana cost.",
        "Target opponent reveals a nonland card at random from their hand.",
        "Exile up to three target cards from your opponents' graveyards.",
        "Switch target creature's power and toughness.",
        "Conjure two random cards from ~'s spellbook into your hand.",
        "Return target nontoken, nonland permanent to its owner's hand. If ~ was kicked, conjure a duplicate of that card into your hand."
      ]
    -- Yours, off the zone the words name and no other.
    Spec.assertEqWith
      s
      "a card put into your hand"
      (Foldable.concatMap events ["Whenever a creature card is put into your hand from your library, you gain 1 life.", "Whenever a card in your graveyard is put into your hand, you gain 1 life."])
      [ TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Library) {LeavesZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.HasCardType CardType.Creature, yours]), LeavesZoneTrigger.to = Just Zone.Hand, LeavesZoneTrigger.whose = Just PlayerRelation.You},
        TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching yours, LeavesZoneTrigger.to = Just Zone.Hand, LeavesZoneTrigger.whose = Just PlayerRelation.You}
      ]
    -- Chance picks them, of those cards alone.
    Spec.assertEqWith
      s
      "two at random"
      ( do
          Effect.MoveToZone m <- effects "Seek two creature cards from among the top ten cards of your library."
          ObjectRef.ChosenCardFromAmong c <- [MoveToZone.ref m]
          pure (ChosenCardFromAmong.count c, ChosenCardFromAmong.selection c)
      )
      [(HowMany.Exactly (Quantity.Literal 2), CardSelection.AtRandom)]
    Spec.assertEqWith
      s
      "for good, or until the turn ends"
      ( do
          Effect.ModifyTarget m <- Foldable.concatMap effects ["Switch target creature's power and toughness.", "Switch target creature's power and toughness until end of turn."]
          pure (ModifyTarget.duration m)
      )
      [Duration.Indefinite, Duration.UntilEndOfTurn]
    Spec.assertEqWith
      s
      "one of three keywords, perpetually"
      ( do
          c <- clauses "Target creature perpetually gains your choice of menace, deathtouch, or lifelink."
          Effect.ModifyTarget m <- Foldable.toList (Clause.effects c)
          pure (ModifyTarget.duration m, fmap (Foldable.length . OrElse.siblings) (Clause.orElse c))
      )
      (replicate 3 (Duration.Perpetual, Just 2))

  Spec.it s "reads what is chosen, paid and copied as something enters, and what enters with counters" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        having choices = permanent {Scope.choices = Set.fromList choices}
        spell = Scope.empty
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        parsed scope = Ability.parse scope . Text.toLower . Text.pack
        yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
        entries text = do
          Ability.Entering r <- parsed permanent text
          ReplacementEffect.EntryR e <- [PrintedReplacement.effect r]
          pure (PrintedReplacement.condition r, EntryR.matching e, EntryR.rewrite e)
        clauses text = do
          Ability.Spell modal <- parsed spell text
          mode <- Foldable.toList (Modal.modes modal)
          Foldable.toList (Mode.clauses mode)
        laid text = fmap (fmap (\e -> case e of Effect.MoveToZone m -> Map.toList (EntryRiders.counters (MoveToZone.riders m)); _ -> []) . Foldable.toList . Clause.effects) (clauses text)
        counted n = EntryRewrite.WithCounters (WithCounters.one CounterKind.PlusOnePlusOne n)
    Foldable.traverse_
      (rare permanent)
      [ "As ~ enters, choose a number between 0 and 10.",
        "As ~ enters, choose 2, 3, or 4 at random.",
        "As ~ enters, choose left or right.",
        "As ~ enters, choose two players.",
        "As ~ enters, choose another creature you control.",
        "As ~ enters, sacrifice any number of permanents. ~ enters with that many +1/+1 counters on it.",
        "As ~ enters, you may sacrifice any number of artifacts. If you do, it enters with twice that many +1/+1 counters on it.",
        "As ~ enters, you may return a nonland permanent you control to its owner's hand. If you do, ~ enters with a +1/+1 counter on it.",
        "~ enters under the control of an opponent of your choice.",
        "~ enters with two +1/+1 counters on it if it wasn't cast or no mana was spent to cast it.",
        "If you attacked this turn, you may have ~ enter as a copy of any creature on the battlefield.",
        "You may have ~ enter as a copy of any permanent that entered this turn.",
        "You may have ~ enter as a copy of any creature card in a graveyard. When you do, exile that card.",
        "If a nontoken creature would enter and it wasn't cast, exile it instead.",
        "Whenever you cast a creature spell, it enters with an additional +1/+1 counter on it.",
        "{T}: This turn, each creature you control enters with an additional +1/+1 counter on it.",
        "Each player may attack only the nearest opponent in the chosen direction and planeswalkers controlled by that opponent."
      ]
    rare (having [Scope.Number]) "Creature spells with mana value equal to the chosen number can't be cast."
    rare (having [Scope.Number]) "~ has protection from each mana value other than the chosen number."
    rare (having [Scope.Object]) "The chosen creature gets +1/+1."
    -- Of none chosen there is nothing to say (CR 607.2d).
    Spec.assertEqWith s "no number chosen" (Foldable.length (parsed permanent "Creature spells with mana value equal to the chosen number can't be cast.")) 0
    Spec.assertEqWith s "no creature chosen" (Foldable.length (parsed permanent "The chosen creature gets +1/+1.")) 0
    -- What another casts, or puts there, is not cast from your hand.
    Spec.assertEqWith
      s
      "not from your hand"
      (entries "~ enters with a +1/+1 counter on it if you didn't cast it from your hand.")
      [(Nothing, Filter.And [Filter.IsSource, Filter.Not (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You), Filter.HeldBy Holder.Caster (ControllerRelation.Related PlayerRelation.You)])], counted (Quantity.Literal 1))]
    -- Two of the color for each.
    Spec.assertEqWith
      s
      "two green mana"
      (entries "~ enters with a +1/+1 counter on it for each {G}{G} spent to cast it.")
      [(Nothing, Filter.IsSource, counted (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.ManaSpent (ManaSpent.OfType (ManaType.Colored Color.Green) CostPortion.TotalCost ColorWording.Unwritten)) (Quantity.Literal 2)))))]
    -- Yours alone, and only since the turn began.
    Spec.assertEqWith
      s
      "a card of yours"
      (fmap (\(_, _, r) -> case r of EntryRewrite.AsCopy c -> Just (AsCopy.eligible c); _ -> Nothing) (entries "You may have ~ enter as a copy of any creature card in your graveyard that was put there from the battlefield this turn."))
      [Just (Filter.And [Filter.HasCardType CardType.Creature, Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Battlefield, EnteredZone.to = Zone.Graveyard, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])]
    -- Asked once, before the card leaves the graveyard (CR 608.2h).
    let mastered = "Put target creature card from a graveyard onto the battlefield under your control. If there are two or more instant and/or sorcery cards in your graveyard, that creature enters with two additional +1/+1 counters on it."
        one n kind = [(EntryCounter.unconditional kind, Quantity.Literal n)]
    Spec.assertEqWith s "with counters or without" (laid mastered) [[[]], [[]], [one 2 CounterKind.PlusOnePlusOne]]
    Spec.assertEqWith s "asked first" (fmap (Maybe.isJust . Clause.condition) (clauses mastered)) [False, True, True]
    Spec.assertEqWith s "each of them" (laid "Put two target creature cards from graveyards onto the battlefield under your control. Each of them enters with an additional -1/-1 counter on it.") [[one 1 CounterKind.MinusOneMinusOne]]
    -- Said better by the instruction itself.
    inWording spell "Put two target creature cards from graveyards onto the battlefield under your control with an additional -1/-1 counter on each of them."
    Spec.assertEqWith s "yours or not" (Foldable.length (filter (\(_, f, _) -> f == Filter.And [Filter.HasCardType CardType.Creature, yours]) (entries "Creatures you control enter as a copy of enchanted creature."))) 1

  Spec.it s "reads what is said of counters on each of several, suspended cards and those who don't pay" $ do
    let rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        slot = SlotName.MkSlotName . Text.pack
        clauses text = do
          ability <- Ability.parse permanent (Text.pack text)
          modal <- case ability of
            Ability.Triggered a -> [TriggeredAbility.modal a]
            Ability.Activated a -> [ActivatedAbility.modal a]
            _ -> []
          mode <- Foldable.toList (Modal.modes modal)
          Foldable.toList (Mode.clauses mode)
        effects text = clauses text >>= Foldable.toList . Clause.effects
    Foldable.traverse_
      (rare permanent)
      [ "Whenever ~ attacks, distribute two +1/+1 counters among one or two target creatures, then double the number of +1/+1 counters on each of those creatures.",
        "Whenever ~ attacks, choose any number of target creatures. Double the number of +1/+1 counters on each of them.",
        "{T}: Double the number of each kind of counter on each creature you control.",
        "{T}: Remove a loyalty counter from each of any number of permanents you control. Exile that many cards from the top of your library.",
        "Whenever ~ attacks, you may remove a lore counter from each of any number of Sagas you control. Put a +1/+1 counter on ~ for each lore counter removed this way.",
        "Whenever you attack, you may remove a +1/+1 counter from each of two creatures you control. If you do, draw a card.",
        "{T}: Remove two time counters from each permanent and each suspended card.",
        "{T}: Put two time counters on each permanent with a time counter on it and each suspended card.",
        "Whenever ~ attacks, put a time counter on it for each suspended card you own and each other permanent you control with a time counter on it.",
        "{1}{R}, Remove a time counter from a permanent you control or suspended card you own: ~ gets +2/+0 until end of turn.",
        "Whenever you cast a spell, if ~ is suspended, remove a time counter from it.",
        "{T}: Return target nonland permanent or suspended card to its owner's hand.",
        "{T}: Remove a counter from another target permanent or opponent.",
        "{T}: Remove up to three stun counters from among all permanents.",
        "{T}: Remove any number of counters from among permanents on the battlefield.",
        "At the beginning of your upkeep, you may move any number of +1/+1 counters from ~ onto other creatures.",
        "Whenever you put one or more counters on another creature, you may put the same number and kind of counters on ~.",
        "{T}: Put your choice of a counter from among first strike, vigilance, and lifelink on ~.",
        "{T}: Put a +1/+1 counter and a counter from among flying, first strike, or lifelink on target creature.",
        "~ enters with your choice of a +1/+1, first strike, or vigilance counter on it.",
        "For each kind of counter on ~, each other Dinosaur you control enters with a counter of that kind on it.",
        "{T}: Look at the top seven cards of your library. You may put a creature card from among them onto the battlefield with a shield counter on it. Put the rest on the bottom of your library in a random order.",
        "{T}: You may tap any number of untapped Vampires you control. If you do, put a +1/+1 counter on each of those Vampires.",
        "At the beginning of your end step, each player loses 4 life unless they sacrifice a nontoken creature of their choice.",
        "When ~ enters, each opponent sacrifices a permanent of their choice unless they pay {1}.",
        "Whenever ~ attacks, for each blight counter on it, each opponent loses 4 life unless that player sacrifices a nonland permanent of their choice or discards a card.",
        "When ~ enters, put two +1/+1 counters on target creature. When you do, destroy up to one target artifact."
      ]
    rare Scope.empty "As an additional cost to cast ~, you may remove any number of +1/+1 counters from among creatures you control. ~ costs {2} less to cast for each counter removed this way."
    let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
        bearing = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1)
        picked text = Maybe.mapMaybe (\e -> case e of Effect.ChoosePermanents c -> Just (ChosenPermanents.filter (ChoosePermanents.permanents c)); _ -> Nothing) (effects text)
        pair = Filter.And [Filter.HasCardType CardType.Creature, yours, bearing CounterKind.PlusOnePlusOne]
        lost text = Maybe.mapMaybe (\e -> case e of Effect.LoseLife l -> Just (LifeLoss.player l); _ -> Nothing) (effects text)
    -- Only what has one to remove, of which so many must be there to pick (CR
    -- 608.2d), and what is counted is what came off.
    Spec.assertEqWith s "each with one" (picked "{t}: remove a loyalty counter from each of any number of permanents you control.") [Filter.And [yours, bearing CounterKind.Loyalty]]
    Spec.assertEqWith s "two there" (Maybe.mapMaybe Clause.condition (clauses "whenever you attack, you may remove a +1/+1 counter from each of two creatures you control. if you do, draw a card.")) [Condition.Compares (Compares.MkCompares (Quantity.Count (Count.members Zone.Battlefield Count.anyone pair)) Comparison.AtLeast (Quantity.Literal 2))]
    Spec.assertEqWith s "that many removed" (Maybe.mapMaybe (\e -> case e of Effect.PutCounters p -> Just (PutCounters.quantity p); _ -> Nothing) (effects "whenever ~ attacks, you may remove a lore counter from each of any number of sagas you control. put a +1/+1 counter on ~ for each lore counter removed this way.")) [Quantity.InSlot (slot "removed")]
    -- CR 118.12a: each opponent pays or not, and those who don't lose it.
    Spec.assertEqWith s "who loses it" (lost "when ~ enters, each opponent loses 3 life unless that player discards a card.") [PlayerRef.EachInSlot (slot "thosePlayers")]
    Spec.assertEqWith s "who pays" (Maybe.mapMaybe (fmap PayGate.payer . Clause.payGate) (clauses "when ~ enters, each opponent loses 3 life unless that player discards a card.")) [PlayerRef.Relative PlayerRelation.Opponent]
    -- Once for every two put there.
    Spec.assertEqWith s "when you do" (Maybe.mapMaybe (\e -> case e of Effect.ForEachNumber f -> Just (ForEachNumber.upTo f); _ -> Nothing) (effects "when ~ enters, put two +1/+1 counters on target creature. when you do, destroy up to one target artifact.")) [Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.InSlot (slot "placed")) (Quantity.Literal 2)))]
    -- CR 702.62b: yours alone, of those suspended.
    Spec.assertEqWith s "yours, suspended" (Maybe.mapMaybe (\e -> case e of Effect.RemoveCounters r | ObjectRef.EachCard f <- RemoveCounters.ref r -> Just f; _ -> Nothing) (effects "{t}: remove two time counters from each suspended card you own.")) [Filter.And [Filter.IsInZone Zone.Exile, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), Filter.HasKeywordFamily KeywordFamily.Suspend, bearing CounterKind.Time]]
    -- Of no event, there is no number or kind.
    Spec.assertEqWith s "no counters put" (Foldable.length (Ability.parse permanent (Text.pack "when ~ enters, put the same number and kind of counters on ~."))) 0

  -- CR 107.3.
  Spec.it s "reads a token of X/X" $
    Foldable.for_
      [ "{X}{G}, {T}: Create an X/X green Ooze creature token.",
        "{T}: Create an X/X green Ooze creature token with trample, where X is the number of creatures you control.",
        "{T}: Create two X/X green Ooze creature tokens, where X is the number of creatures you control."
      ]
      (inWording Scope.empty {Scope.permanent = True})

  Spec.it s "reads about phases, phasing and goading" $ do
    Foldable.for_
      [ "Whenever ~ attacks, after this phase, there is an additional combat phase.",
        "{3}: After this main phase, there is an additional combat phase followed by an additional main phase.",
        "When ~ enters, if it's your main phase, there is an additional combat phase after this phase followed by an additional main phase.",
        "Skip your draw step.",
        "Players skip their untap steps.",
        "{0}: Destroy ~. You skip your next turn.",
        "When ~ enters, target opponent skips their next combat phase.",
        "When ~ enters, target player skips all combat phases of their next turn.",
        "{W}: ~ phases out.",
        "When ~ enters, any number of other target creatures you control phase out.",
        "Goaded creatures your opponents control can't block.",
        "When ~ enters, target opponent creates a tapped 2/2 black Bird creature token with flying. The token is goaded for the rest of the game.",
        "At the beginning of each of your main phases, add {G}{G}."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let skipped text = Ability.parse Scope.empty {Scope.permanent = True} (Text.pack text) >>= instructions >>= \e -> case e of Effect.SkipPhase k -> [(SkipPhase.uses k, SkipPhase.duration k)]; _ -> []
        instructions a = do
          Ability.Triggered t <- [a]
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          Foldable.toList (Clause.effects clause)
    -- CR 614.10a: the next one waits; every one this turn does not.
    Spec.assertEqWith s "the next draw step" (skipped "when ~ enters, you skip your next draw step.") [(Uses.Once, Duration.Indefinite)]
    Spec.assertEqWith s "this turn's draw step" (skipped "when ~ enters, you skip your draw step this turn.") [(Uses.Unlimited, Duration.UntilEndOfTurn)]

  Spec.it s "reads a choice of keywords or counters" $ do
    Foldable.for_
      [ "{2}: Target creature gains your choice of flying, trample, or haste until end of turn.",
        "{2}: Target creature gets +1/+1 and gains your choice of deathtouch or lifelink until end of turn.",
        "{T}: Target creature loses your choice of flying, first strike, or trample until end of turn.",
        "{2}: Put your choice of a flying counter or a lifelink counter on target creature.",
        "{2}: Put target creature on your choice of the top or bottom of its owner's library."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    -- CR 608.2d: each in place of the others, and the first of them of none.
    let siblings = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack "target creature gets +1/+1 and gains your choice of deathtouch or lifelink until end of turn.")
          mode <- Foldable.toList (Modal.modes m)
          pure (fmap (fmap OrElse.siblings . Clause.orElse) (Foldable.toList (Mode.clauses mode)))
    Spec.assertEqWith s "in place of" siblings [[Nothing, Just (Set.singleton (ClauseIndex.MkClauseIndex 2)), Just (Set.singleton (ClauseIndex.MkClauseIndex 1))]]

  Spec.it s "reads about excess damage" $ do
    Foldable.for_
      [ "~ deals 4 damage to target creature. Excess damage is dealt to that creature's controller instead.",
        "~ deals 4 damage to target creature. You gain life equal to the amount of excess damage dealt this way.",
        "~ deals 6 damage to target creature. If excess damage was dealt this way, draw a card."
      ]
      (inWording Scope.empty)
    inWording Scope.empty {Scope.permanent = True} "Whenever a creature an opponent controls is dealt excess noncombat damage, draw a card."
    -- CR 120.10: counted only where it is asked for.
    let tallied text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          clause <- Foldable.toList (Mode.clauses mode)
          e <- Foldable.toList (Clause.effects clause)
          case e of Effect.DealDamage d -> [Maybe.isJust (DealDamage.excessTally d)]; _ -> []
    Spec.assertEqWith s "asked for" (tallied "~ deals 6 damage to target creature. if excess damage was dealt this way, draw a card.") [True]
    Spec.assertEqWith s "not asked for" (tallied "~ deals 6 damage to target creature. draw a card.") [False]

  Spec.it s "reads what creatures must do in combat" $ do
    Foldable.for_
      [ "Target creature attacks this turn if able.",
        "Target creature attacks you this turn if able.",
        "Target creature attacks or blocks this turn if able.",
        "Target creature blocks target creature this turn if able.",
        "Target creature must be blocked this turn if able.",
        "All creatures able to block target creature this turn do so.",
        "Target creature gets +3/+3 until end of turn and must be blocked this turn if able.",
        "Until your next turn, creatures your opponents control attack each combat if able and attack a player other than you if able.",
        "Target creature attacks during its controller's next combat phase if able.",
        "You choose which creatures attack this turn.",
        "You choose which creatures block this turn and how those creatures block."
      ]
      (inWording Scope.empty)
    let requirements text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          clause <- Foldable.toList (Mode.clauses mode)
          e <- Foldable.toList (Clause.effects clause)
          case e of Effect.RequireBlock b -> [RequireBlock.arity b]; _ -> []
    -- CR 509.1c: one requirement, or one on each creature.
    Spec.assertEqWith s "must be blocked" (requirements "target creature must be blocked this turn if able.") [RequirementArity.AnySubject]
    Spec.assertEqWith s "all do so" (requirements "all creatures able to block target creature this turn do so.") [RequirementArity.EachSubject]
    -- "It" is what attacks, not the creature targeted between.
    let blocked text = do
          Ability.Triggered t <- Ability.parse Scope.empty {Scope.permanent = True} (Text.pack text)
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          e <- Foldable.toList (Clause.effects clause)
          case e of Effect.RequireBlock b -> [RequireBlock.attacker b]; _ -> []
    Spec.assertEqWith s "it" (blocked "whenever ~ attacks, target creature blocks it this turn if able.") [Just (RestrictedCreatures.Named (ObjectRef.InSlot Target.selfSlot))]

  Spec.it s "reads creatures leaving combat and what they fight" $ do
    Foldable.for_
      [ "{T}: Remove target attacking creature from combat.",
        "{T}: Untap target attacking creature and remove it from combat.",
        "{T}: Destroy target creature blocking ~.",
        "{T}: Destroy target creature blocked by ~.",
        "{T}: Destroy target creature blocking or blocked by ~.",
        "{T}: Tap target creature that's attacking you.",
        "{T}: Tap target creature that's attacking you or a planeswalker you control.",
        "{T}: ~ can block an additional creature this turn.",
        "Whenever ~ becomes tapped, you may draw a card. Do this only once each turn."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    -- CR 603.2h: an instruction nobody may decline is not one to take once.
    Spec.assertEqWith s "once each turn" (Foldable.length (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "whenever ~ becomes tapped, draw a card. do this only once each turn."))) 0
    -- CR 113.3a: a permanent's paragraph is no spell ability.
    let ends kind = Foldable.length (Ability.parse Scope.empty {Scope.kinds = Set.singleton (Filter.HasCardType kind)} (Text.pack "at end of combat, draw a card."))
    Spec.assertEqWith s "a permanent" (ends CardType.Creature) 1

  -- CR 506.5, 508.1, 508.7, 509.1, 509.3d, 509.4, 510.1c, 701.35a.
  Spec.it s "reads what blocked this turn, what must attack or block, and what attacking costs for a time" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        hosted host = Scope.empty {Scope.permanent = True, Scope.host = [Text.pack host]}
    Foldable.for_
      [ "Tap all creatures blocking target attacking creature.",
        "Return all creatures blocking or blocked by target creature to their owner's hand.",
        "Destroy target creature that blocked or was blocked by a legendary creature this turn.",
        "Destroy target blocking creature. Creatures that were blocked by that creature this combat gain trample until end of turn.",
        "Choose target creature. At this turn's next end of combat, destroy all creatures that blocked or were blocked by it this turn.",
        "Remove target creature from combat. Creatures it was blocking that had become blocked by only that creature this combat become unblocked. You may have it block an attacking creature of your choice.",
        "Remove target creature from combat. Creatures it was blocking that hadn't become blocked by another creature this combat become unblocked, then it blocks an attacking creature of your choice.",
        "Attacking creatures become blocked.",
        "Two target attacking creatures become blocked. ~ deals 1 damage to each of those creatures.",
        "Until your next turn, creatures can't attack you.",
        "Until your next turn, target creature can't attack or block and its activated abilities can't be activated.",
        "Choose target nonland permanent. Until your next turn, it can't attack or block, and its activated abilities can't be activated.",
        "Two target blocked creatures assign their combat damage this turn as though they weren't blocked.",
        "You may have creatures you control assign their combat damage this turn as though they weren't blocked."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "When ~ dies during combat, it deals 6 damage to each creature it blocked this combat.",
        "When ~ blocks, at end of combat, destroy it and all creatures it blocked this turn.",
        "{U}: Regenerate ~. Activate only if ~ blocked or was blocked by a blue creature this turn.",
        "At the beginning of combat on your turn, choose an opponent at random. ~ attacks that player this combat if able.",
        "When ~ enters during the declare attackers step, you may reselect which player or permanent target attacking creature is attacking.",
        "{2}: Put a +1/+1 counter on ~, then you may reselect which player ~ is attacking. Only the player ~ is attacking may activate this ability and only during the declare attackers step.",
        "{T}: Remove target blocking creature from combat. Activate only during the declare blockers step.",
        "When ~ enters, until your next turn, creatures can't attack you or planeswalkers you control unless their controller pays {2} for each of those creatures.",
        "{X}{U}: This turn, creatures can't attack unless their controller pays {X} for each attacking creature they control.",
        "{X}{R}: This turn, creatures can't block unless their controller pays {X} for each blocking creature they control.",
        "At the beginning of your upkeep, sacrifice ~ unless you put two cards from your graveyard on the bottom of your library.",
        "Each opponent must attack with at least one creature each combat if able.",
        "Each opponent must attack you or a planeswalker you control with at least one creature each combat if able.",
        "~ can't attack unless a creature with greater power also attacks.",
        "~ can't block unless a black or green creature also blocks.",
        "~ can't attack unless at least two other creatures attack.",
        "~ can't block unless at least two other creatures block.",
        "~ must be blocked if able, and ~ must be blocked by two or more creatures if able.",
        "As long as ~ is attacking, creatures can't block unless their controller pays {1} for each of those creatures.",
        "Nonblue creatures can't block creatures you control unless their controller pays 1 life for each blocking creature they control.",
        "All creatures can attack your opponents and planeswalkers your opponents control as though those creatures had haste.",
        "As long as ~ is attacking, for each creature you control, you may have that creature assign its combat damage as though it weren't blocked.",
        "During combat, players can't cast instant spells or activate abilities that aren't mana abilities."
      ]
      (wanting standing)
    wanting (hosted "equipped creature") "Equipped creature gets +3/+1 and must be blocked by an Eldrazi if able."
    Foldable.for_
      [ "Enchanted creature can attack as though it had haste.",
        "Enchanted creature's controller may have it assign its combat damage as though it weren't blocked."
      ]
      (wanting (hosted "enchanted creature"))
    let modes text = do
          ability <- Ability.parse standing (Text.pack text) <> Ability.parse Scope.empty (Text.pack text)
          modal <- case ability of
            Ability.Activated a -> [ActivatedAbility.modal a]
            Ability.Spell m -> [m]
            _ -> []
          Foldable.toList (Modal.modes modal)
        effects text = ListUtils.nubOrd (modes text >>= Foldable.toList . Mode.clauses >>= Foldable.toList . Clause.effects)
        rules text = do
          Ability.Static x <- Ability.parse standing (Text.pack text)
          [Static.rules x]
        roads text = ListUtils.nubOrd $ do
          TargetSlot.MkTargetSlot {TargetSlot.filter = Just f} <- modes text >>= Foldable.toList . Mode.targetSlots
          roadsOf f
        roadsOf f = case f of
          Filter.And fs -> foldMap roadsOf fs
          Filter.Or fs -> foldMap roadsOf fs
          Filter.DeclaredThisTurn _ (DeclaredRole.BlockedBy (Just (road, _))) -> [road]
          _ -> []
        given text = do
          Effect.ModifyTarget m <- effects text
          ObjectRef.EachMatching f <- [ModifyTarget.ref m]
          roadsOf f
    -- What was put onto the battlefield blocking is what a creature was blocked by,
    -- and yet blocked nothing.
    Spec.assertEqWith s "blocked by a creature, however it came to block" (roads "destroy target creature that blocked or was blocked by a legendary creature this turn.") [BlockRoads.AnyRoad]
    Spec.assertEqWith s "blocked by that creature, which blocked" (given "destroy target blocking creature. creatures that were blocked by that creature this combat gain trample until end of turn.") [BlockRoads.ExceptEntering]
    let unblocking text = Maybe.mapMaybe (\e -> case e of Effect.RemoveFromCombat r -> Just (RemoveFromCombat.unblocking r); _ -> Nothing) (effects text)
    Spec.assertEqWith s "still blocked" (unblocking "remove target creature from combat.") [Unblocking.StayBlocked]
    Spec.assertEqWith s "no longer blocked" (unblocking "remove target creature from combat. creatures it was blocking that had become blocked by only that creature this combat become unblocked.") [Unblocking.SoleBlockedUnblocked]
    -- CR 109.5: whose attackers pay, by whom they attack.
    let taxes text = Maybe.mapMaybe (\e -> case e of Effect.AffectPlayers a | PlayerEffect.CostToAttack c <- AffectPlayers.effect a -> Just (AffectPlayers.players a, AttackCost.scope c); _ -> Nothing) (effects text)
        scoped = AffectedPlayers.Scoped . PlayerScope.Related
        kinds = Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker]
    Spec.assertEqWith s "to attack you or yours" (taxes "until your next turn, creatures can't attack you or planeswalkers you control unless their controller pays 2 life for each of those creatures.") [(scoped PlayerRelation.You, AttackCostScope.Protecting kinds)]
    Spec.assertEqWith s "to attack anyone" (taxes "{x}{u}: this turn, creatures can't attack unless their controller pays {x} for each attacking creature they control.") [(scoped PlayerRelation.AnyPlayer, AttackCostScope.EveryAttack)]
    -- CR 508.7: a player alone, or what else may be attacked.
    let reselected text = Maybe.mapMaybe (\e -> case e of Effect.ReselectAttack r -> Just (ReselectAttack.attacked r); _ -> Nothing) (effects text)
    Spec.assertEqWith s "which player" (reselected "{2}: you may reselect which player ~ is attacking.") [ReselectedAttack.Among (Set.singleton AttackTargetKind.OfPlayer)]
    Spec.assertEqWith s "which player or permanent" (reselected "{2}: you may reselect which player or permanent target attacking creature is attacking.") [ReselectedAttack.Among (Set.fromList [minBound .. maxBound])]
    -- CR 608.2d: chosen as it resolves, not as damage is assigned.
    Spec.assertEqWith s "settled as it resolves" (Maybe.mapMaybe (\e -> case e of Effect.ModifyTarget m -> Just (ModifyTarget.modification m); _ -> Nothing) (effects "{2}: you may have ~ assign its combat damage this turn as though it weren't blocked.")) [Modification.AssignCombatDamageAs CombatDamageObligation.Mandatory CombatDamageOption.AsThoughUnblocked]
    -- CR 508.1d, 509.1c: one requirement, on them all or on any one of these.
    let attacks text = fmap (\q -> (AttackRequirement.arity q, AttackRequirement.object q)) (rules text >>= RuleAbilities.attackRequirements)
        blocks text = fmap (\q -> (BlockRequirement.subject q, BlockRequirement.blockers q)) (rules text >>= RuleAbilities.blockRequirements)
    Spec.assertEqWith s "with one creature" (attacks "each opponent must attack with at least one creature each combat if able.") [(RequirementArity.AnySubject, Nothing)]
    Spec.assertEqWith s "you or yours" (attacks "each opponent must attack you or a planeswalker you control with at least one creature each combat if able.") [(RequirementArity.AnySubject, Just RequiredDefender.ControllerOrTheirPlaneswalkers)]
    Spec.assertEqWith s "by an Eldrazi" (blocks "~ must be blocked by an eldrazi if able.") [(Just (Affected.Matching (Filter.HasSubtype (Subtype.Listed ListedSubtype.Eldrazi))), RequiredBlockers.AtLeast 1)]
    Spec.assertEqWith s "by two" (blocks "~ must be blocked by two or more creatures if able.") [(Nothing, RequiredBlockers.AtLeast 2)]
    let company text = Maybe.mapMaybe (\r -> case r of CombatRestriction.CantAttackAlone a -> Just (AloneUnless.alongside a, AloneUnless.others a); _ -> Nothing) (rules text >>= RuleAbilities.combatRestrictions)
    Spec.assertEqWith s "beside a Goblin" (company "~ can't attack unless a goblin also attacks.") [(Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Goblin)), CompanyCount.AtLeastOthers 1)]
    Spec.assertEqWith s "beside two others" (company "~ can't attack unless at least two other creatures attack.") [(Nothing, CompanyCount.AtLeastOthers 2)]
    let activators text = do
          Ability.Activated a <- Ability.parse standing (Text.pack text)
          [ActivatedAbility.activator a]
    Spec.assertEqWith s "whom it attacks" (activators "{2}: you may reselect which player ~ is attacking. only the player ~ is attacking may activate this ability and only during the declare attackers step.") [Activator.Player (PlayerRef.AttackedByBound Nothing Target.selfSlot)]

  -- CR 607.2a, 406.3, 201.2a.
  Spec.it s "reads cards exiled with the source, and things of one name" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        effects scope text = do
          Ability.Spell m <- Ability.parse scope (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          clause <- Foldable.toList (Mode.clauses mode)
          Foldable.toList (Clause.effects clause)
    Foldable.for_
      [ "{T}: Put a creature card exiled with ~ onto the battlefield under your control.",
        "{T}: Put a card you own exiled with ~ into your hand.",
        "{T}: Return target card exiled with ~ to its owner's hand.",
        "When ~ dies, return all cards exiled with it to the battlefield under their owners' control.",
        "When ~ leaves the battlefield, put each card exiled with it into its owner's hand.",
        "When ~ leaves the battlefield, each player returns to the battlefield all cards they own exiled with it.",
        "Put a card exiled with ~ into its owner's graveyard: ~ gets +2/+2 until end of turn.",
        "~ has all activated abilities of all creature cards exiled with it.",
        "~ gets +3/+3 as long as there are three or more cards exiled with ~.",
        "~ has flying as long as a card is exiled with ~.",
        "You may play lands from among cards exiled with ~.",
        "You may look at cards exiled with ~.",
        "You may look at cards exiled with ~, and you may play lands and cast spells from among those cards.",
        "You may cast creature spells from among cards you own exiled with ~.",
        "{T}: Until end of turn, you may cast a creature spell from among cards exiled with ~.",
        "Whenever ~ attacks, you may cast an Ally spell from among cards you own exiled with ~.",
        "{T}: Exile the top card of your library face down.",
        "{T}: Exile a card from your hand face down. You may look at it for as long as it remains exiled.",
        "{T}: Exile the top two cards of your library face down. You may look at and play those cards for as long as they remain exiled.",
        "When ~ enters, exile target nonland permanent. For as long as that card remains exiled, its owner may play it.",
        "{T}: Exile the top card of your library. For as long as that card remains exiled, you may play it if you control a Kavu."
      ]
      (wanting standing)
    Foldable.for_
      [ "Target creature and all other creatures with the same name as that creature get -3/-3 until end of turn.",
        "Return target nonland permanent and all other permanents with the same name as that permanent to their owners' hands.",
        "Destroy target land and all other lands with the same name as that land.",
        "Exile target creature an opponent controls and all other creatures that player controls with the same name as that creature.",
        "Exile target creature and all other creatures its controller controls with the same name as that creature."
      ]
      (wanting Scope.empty)
    wanting standing "Whenever a player casts a spell, that player gains X life, where X is the number of cards in all graveyards with the same name as that spell."
    -- CR 601.3: the condition is asked of each play, not once as it resolves.
    let asked = do
          Effect.GrantPlayFromExile g <- effects Scope.empty "exile the top card of your library. you may play it this turn if you control an artifact."
          [Maybe.isJust (GrantPlayFromExile.condition g)]
    Spec.assertEqWith s "a condition on playing" asked [True]
    -- Cards nobody may look at are not chosen but taken at random.
    let taken veil = do
          Ability.Activated a <- Ability.parse standing {Scope.veil = veil} (Text.pack "{t}: put a card exiled with ~ into its owner's hand.")
          mode <- Foldable.toList (Modal.modes (ActivatedAbility.modal a))
          clause <- Foldable.toList (Mode.clauses mode)
          Effect.MoveToZone m <- Foldable.toList (Clause.effects clause)
          [case MoveToZone.ref m of ObjectRef.OneAmong CardSelection.AtRandom _ -> True; _ -> False]
    Spec.assertEqWith s "unseen" (fmap taken [Scope.Bare, Scope.Unseen]) [[False], [True]]
    -- A spell's exiled card out of reach is no pile of a source's.
    Spec.assertEqWith s "no source" (Foldable.length (Ability.parse Scope.empty (Text.pack "search your library for a card with the same name as the exiled card, reveal it, put it into your hand, then shuffle."))) 0

  -- CR 106.6, 122.6, 201.2, 607.1d, 607.2a, 614.1a, 702.1c, 702.167c.
  Spec.it s "reads the rest of what is exiled with the source, the keywords some of a kind have, and names shared" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        modes text = do
          ability <- Ability.parse standing (Text.pack text)
          modal <- case ability of
            Ability.Triggered a -> [TriggeredAbility.modal a]
            Ability.Activated a -> [ActivatedAbility.modal a]
            _ -> []
          Foldable.toList (Modal.modes modal)
        effects text = modes text >>= Foldable.toList . Mode.clauses >>= Foldable.toList . Clause.effects
        count text = Foldable.length (Ability.parse standing (Text.pack text))
    Foldable.for_
      [ "At the beginning of each combat, creatures you control gain first strike until end of turn if a creature you control has first strike. The same is true for flying, hexproof, and trample.",
        "Whenever ~ attacks, it gains flying until end of turn if you control a creature with flying. The same is true for lifelink and menace.",
        "At the beginning of combat on your turn, creatures you control gain flying until end of turn if a creature card in your graveyard has flying. The same is true for reach and protection.",
        "~ has flying as long as an exiled card used to craft it has flying. The same is true for haste and protection.",
        "When ~ enters, you gain life equal to the mana value of the exiled card used to craft it.",
        "When ~ enters, you gain life equal to the total power of the exiled cards used to craft it.",
        "{T}: For each color among the exiled cards used to craft it, add one mana of that color.",
        "If a nontoken creature an opponent controls would die, exile that card with an ice counter on it instead.",
        "If a card you didn't control would be put into an opponent's graveyard from anywhere, exile it instead.",
        "When ~ dies, turn the exiled card face up. If it's a creature card, put it onto the battlefield under your control.",
        "Whenever ~ attacks, look at the top two cards of your library, then exile them face down. Then you may cast a noncreature spell from among cards exiled with ~ without paying its mana cost.",
        "Whenever you cast your first spell during each opponent's turn, look at the top card of that player's library, then exile it face down. You may play that card for as long as it remains exiled.",
        "As long as there are four or more card types among cards exiled with ~, it gets +4/+4 and has trample.",
        "~ gets +1/+1 for each instant and sorcery card exiled with it.",
        "Spells you cast cost {1} less to cast for each card type they share with cards exiled with ~.",
        "Spells you cast cost {1} less to cast for each card with the same name as that spell in your graveyard.",
        "When ~ enters, exile target nonland permanent an opponent controls and all tokens that player controls with the same name as that permanent.",
        "When ~ enters, destroy all Curses attached to you.",
        "{T}: Add {U}. When you spend this mana to cast a spell or activate an ability, copy that spell or ability. You may choose new targets for the copy.",
        "{T}: You get an emblem with \"You may play lands and cast permanent spells from your graveyard.\""
      ]
      (wanting standing)
    -- Each keyword is looked for by itself, among the same creatures.
    let lent text = Maybe.mapMaybe (\e -> case e of Effect.ModifyTarget m | Modification.GainKeywordsAmong k from f <- ModifyTarget.modification m -> Just (k, from, f); _ -> Nothing) (effects text)
        yours holder = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)]
        keywords = [KeywordDesignator.OfKeyword Keyword.Flying, KeywordDesignator.OfKeyword Keyword.Reach]
        among from f = fmap (\k -> (k, KeywordHolders.InZone from, f)) keywords
    Spec.assertEqWith s "creatures that have them" (lent "whenever ~ attacks, it gains flying until end of turn if you control a creature with flying. the same is true for reach.") (among Zone.Battlefield (yours Holder.Controller))
    Spec.assertEqWith s "cards that have them" (lent "whenever ~ attacks, it gains flying until end of turn if a creature card in your graveyard has flying. the same is true for reach.") (among Zone.Graveyard (yours Holder.Owner))
    Spec.assertEqWith s "another keyword than it gains" (count "whenever ~ attacks, it gains flying until end of turn if you control a creature with trample. the same is true for reach.") 0
    let replaced text = do
          Ability.Replacing rs <- Ability.parse standing (Text.pack text)
          ReplacementEffect.ZoneChangeR z <- fmap PrintedReplacement.effect rs
          [z]
    Spec.assertEqWith s "with its counter" (fmap ZoneChangeR.counters (replaced "if a nontoken creature would die, exile that card with a blood counter on it instead.")) [Just (WithCounters.one (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "blood"))) (Quantity.Literal 1))]
    Spec.assertEqWith s "not yours by control" (fmap (ZoneChangePattern.whatObject . ZoneChangeR.matching) (replaced "if a card you didn't control would be put into an opponent's graveyard from anywhere, exile it instead.")) [Filter.And [Filter.IsCard, Filter.Not (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))]]
    -- What is counted is of each spell, not of what makes it cost less.
    let priced text = do
          Ability.Rule a <- Ability.parse standing (Text.pack text)
          PlayerEffect.ModifyCost m <- [PlayerStaticAbility.effect a]
          [CostModifier.countedAgainst m]
    Spec.assertEqWith s "of the spell" (priced "spells you cast cost {1} less to cast for each card with the same name as that spell in your graveyard.") [CountedAgainst.PaidFor]
    Spec.assertEqWith s "of the source" (priced "spells you cast cost {1} less to cast for each card in your graveyard.") [CountedAgainst.ChangeSource]
    -- Whoever's turn it is.
    Spec.assertEqWith s "that player" (Maybe.mapMaybe (\e -> case e of Effect.LookAt l | ObjectRef.TopOfLibrary t <- LookAt.ref l -> Just (TopOfLibrary.player t); _ -> Nothing) (effects "whenever you cast your first spell during each opponent's turn, look at the top card of that player's library, then exile it face down. you may play that card for as long as it remains exiled.")) [PlayerRef.InRole PlayerRole.Active]
    -- "The exiled card" is the one just exiled, and those exiled with the source
    -- are the others too.
    let piles text = fmap (\e -> case e of Effect.OfferCast o | Just (ObjectRef.EachCardInExiledPile _) <- OfferCast.ref o -> True; _ -> False) (drop 1 (effects text))
    Spec.assertEqWith s "the exiled card" (piles "whenever ~ attacks, exile target creature. you may cast the exiled card without paying its mana cost.") [False]
    Spec.assertEqWith s "from among those exiled with it" (piles "whenever ~ attacks, exile target creature. you may cast a noncreature spell from among cards exiled with ~ without paying its mana cost.") [True]
    Spec.assertEqWith s "spells or abilities" (Maybe.mapMaybe (\e -> case e of Effect.AddMana a -> fmap WhenSpent.activations (ManaAddition.whenSpent a); _ -> Nothing) (effects "{t}: add {u}. when you spend this mana to cast a spell or activate an ability, copy that spell or ability.")) [True]
    -- CR 607.1d: exiled with what made it.
    let pools = do
          Ability.Entering r <- Ability.parse standing (Text.pack "as ~ enters, you get an emblem with \"you may play cards exiled with ^.\"")
          ReplacementEffect.EntryR e <- [PrintedReplacement.effect r]
          EntryRewrite.RunEffects _ es <- [EntryR.rewrite e]
          Effect.CreateEmblem c <- Foldable.toList es
          face <- Foldable.toList (Card.faces (CreateEmblem.card c))
          PlayerEffect.CastFrom from <- fmap PlayerStaticAbility.effect (Face.playerAbilities face)
          [CastFromZone.pool from]
    Spec.assertEqWith s "its creator's" pools [PermissionPool.InExiledPile ExiledPile.OfCreator]
    -- "A Curse" is any, where "Curse" would be the name for short.
    let curse = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Enchantment, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Aura, Subtype.Listed ListedSubtype.Curse]}
    Spec.assertEqWith s "a Curse" (Normalise.selfReferences curse (CardName.MkCardName (Text.pack "Curse of Misfortunes")) (Text.pack "search your library for a curse card")) (Text.pack "search your library for a curse card")

  -- CR 201.2, 406.3, 601.3, 607.2a, 608.2d, 614.1a, 702.1c.
  Spec.it s "reads one card of an exiled pile, the others, and what shares a name or a keyword" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        heard = Ability.parse standing . Text.pack
        effects a = do
          m <- case a of
            Ability.Spell m -> [m]
            Ability.Triggered x -> [TriggeredAbility.modal x]
            Ability.Activated x -> [ActivatedAbility.modal x]
            _ -> []
          mode <- Foldable.toList (Modal.modes m)
          clause <- Foldable.toList (Mode.clauses mode)
          Foldable.toList (Clause.effects clause)
    Foldable.for_
      [ "{1}: Choose a card exiled with ~. You may play that card this turn.",
        "Pay 1 life: Choose a creature card exiled with ~.",
        "~ has all activated and triggered abilities of the last chosen card.",
        "{T}: Choose target card exiled with ~. You may cast that card this turn without paying its mana cost. If that spell would be put into a graveyard, put it on the bottom of its owner's library instead.",
        "Whenever ~ attacks, choose a card at random exiled with ~ and put that card into its owner's hand.",
        "At the beginning of your end step, choose a card at random exiled with ~ and put it onto the battlefield tapped.",
        "{T}: Choose a card at random that was exiled with ~. Put that card into its owner's hand.",
        "When ~ dies, return a card exiled with it at random to its owner's hand.",
        "Whenever a nontoken creature dies, you may exile that card. If you do, return each other card exiled with ~ to its owner's graveyard.",
        "Whenever ~ attacks, exile up to one other target creature until ~ leaves the battlefield. If a creature is put into exile this way, return each other card exiled with ~ to the battlefield under its owner's control.",
        "{T}: Return a creature card exiled with ~ to the battlefield under your control. Return each other card exiled with ~ to its owner's hand.",
        "At the beginning of your upkeep, you may exile all cards from your hand face down. If you do, put all other cards you own exiled with ~ into your hand.",
        "{X}, {T}: You may cast any number of spells from among cards exiled with ~ with total mana value X or less without paying their mana costs.",
        "{T}: Cast any number of cards exiled with ~ without paying their mana costs.",
        "Whenever ~ attacks, you may cast an instant or sorcery spell from among cards exiled with it. If that spell would be put into a graveyard, put it on the bottom of its owner's library instead.",
        "Whenever a player casts an instant or sorcery spell, exile it instead of putting it into a graveyard as it resolves.",
        "You may cast spells from among cards exiled with ~. You can't cast more than one spell this way each turn.",
        "Once during each of your turns, you may play a land or cast a spell from among the cards exiled with ~ without paying its mana cost.",
        "{T}: Until end of turn, you may play cards exiled with ~. Spells you cast this way cost {2} less to cast.",
        "{T}: Until end of turn, you may play a card exiled with ~ without paying its mana cost.",
        "When ~ enters, each opponent exiles a card from their hand until ~ leaves the battlefield.",
        "When ~ enters, look at target opponent's hand. You may exile a nonland card from it. For as long as that card remains exiled, its owner may play it. A spell cast this way costs {2} more to cast.",
        "{T}: Look at the top card of your library. You may exile it face down.",
        "Whenever ~ deals combat damage to a player, look at the top card of their library, then exile it face down. For as long as it remains exiled, you may play it.",
        "As long as a card exiled with ~ has flying, ~ has flying. The same is true for first strike, landwalk, protection, and trample.",
        "~ has flying as long as a card exiled with it has flying. The same is true for first strike, hexproof, and vigilance.",
        "If a creature card with flying was exiled with ~'s delve ability, ~ has flying. The same is true for first strike and haste.",
        "As long as a creature card with flying is in a graveyard, ~ has flying. The same is true for fear and shroud.",
        "As long as a card exiled with ~ is a creature card, ~ has the power, toughness, and creature types of the last creature card exiled with it. It's still a Shapeshifter.",
        "Whenever you cast an instant or sorcery spell that has the same name as a card in your graveyard, draw a card.",
        "Whenever a nontoken creature you control enters, if it doesn't have the same name as another creature you control or a creature card in your graveyard, draw a card.",
        "When ~ enters, if you control two or more nonland, nontoken permanents with the same name as one another, draw a card.",
        "{T}: Reveal the top card of your library. If it has the same name as a card in your graveyard, put it into your graveyard. Otherwise, draw a card.",
        "When ~ enters, you may search your library for a card with the same name as another creature you control, reveal it, put it into your hand, then shuffle."
      ]
      (wanting standing)
    Foldable.for_
      [ "Search your library for a card, exile it face down, then shuffle. For as long as that card remains exiled, you may play it.",
        "Search target opponent's library for a card and exile it face down. Then that player shuffles. You may play that card for as long as it remains exiled.",
        "Search your library for a card, exile it face down, then shuffle. You may cast the exiled card without paying its mana cost if that spell's mana value is 4 or less. Put the exiled card into your hand if it wasn't cast this way.",
        "Look at the top two cards of target opponent's library and exile those cards face down. You may play those cards for as long as they remain exiled, and mana of any type can be spent to cast them.",
        "Look at the top card of each player's library, then exile those cards face down. You may play them without paying their mana costs for as long as they remain exiled.",
        "Each player mills four cards. Then you may exile a creature or planeswalker card from each graveyard.",
        "Return target creature card and all other cards with the same name as that card from your graveyard to your hand.",
        "Return target creature card and all other cards with the same name as that card from your graveyard to the battlefield tapped.",
        "Exile target nonland card from a graveyard, all other cards from graveyards with the same name as that card, and all permanents with that name.",
        "Target player reveals their hand. That player discards all nonland cards with the same name as another card in their hand.",
        "Search your library for a card with the same name as target nontoken creature, put that card onto the battlefield, then shuffle.",
        "Search your library for an instant or sorcery card with the same name as a card in your graveyard, reveal it, put it into your hand, then shuffle.",
        "Search your library for up to five land cards that have different names, exile them, then shuffle.",
        "Choose target nontoken creature you control that doesn't have the same name as a token you control. Create a token that's a copy of it.",
        "Sacrifice all Reflections you control."
      ]
      (wanting Scope.empty)
    -- "Other" is than the card the ability itself has just moved, and is of no pile
    -- where it moved none.
    let others text = do
          Effect.MoveToZone m <- heard text >>= effects
          ObjectRef.EachCardInExiledPile e <- [MoveToZone.ref m]
          [EachCardInExiledPile.filter e]
        bound = Just . Filter.Not . Filter.IsBound . SlotName.MkSlotName . Text.pack
    Spec.assertEqWith s "other than the one exiled" (others "whenever a nontoken creature dies, exile it, then return each other card exiled with ~ to its owner's graveyard.") [bound "exiled"]
    Spec.assertEqWith s "other than the one returned" (others "{t}: return a creature card exiled with ~ to the battlefield under your control. return each other card exiled with ~ to its owner's hand.") [bound "returned"]
    Spec.assertEqWith s "other than nothing" (Foldable.length (heard "{t}: return each other card exiled with ~ to its owner's hand.")) 0
    -- Of a card looked for, "another creature" is any but the source; of a
    -- permanent, any but that permanent.
    let sharers f = case f of
          Filter.And fs -> foldMap sharers fs
          Filter.Not g -> sharers g
          Filter.Shares Trait.Name (Anchor.AnyObject _ _ inclusion g) -> [(inclusion, Foldable.elem (Filter.Not Filter.IsSource) (case g of Filter.And gs -> gs; _ -> [g]))]
          _ -> []
        sought = do
          Effect.Search x <- heard "when ~ enters, search your library for a card with the same name as another creature you control, reveal it, put it into your hand, then shuffle." >>= effects
          sharers (Search.filter x)
        aimed = do
          Ability.Activated a <- heard "{t}: destroy target creature that doesn't have the same name as another creature you control."
          mode <- Foldable.toList (Modal.modes (ActivatedAbility.modal a))
          slot <- Foldable.toList (Mode.targetSlots mode)
          foldMap sharers (TargetSlot.filter slot)
    Spec.assertEqWith s "another than the source" sought [(SelfInclusion.IncludesCandidate, True)]
    Spec.assertEqWith s "another than itself" aimed [(SelfInclusion.ExcludesCandidate, False)]
    -- CR 702.1c: a keyword named without its quality is any of the family.
    let shared = do
          Ability.Static x <- heard "as long as a card exiled with ~ has flying, ~ has flying. the same is true for first strike, protection, and hexproof."
          Modification.GainKeywordsAmong k _ _ <- foldMap (Foldable.toList . StaticAbility.modifications) (Static.changes x)
          [k]
    Spec.assertEqWith s "the same is true" shared [KeywordDesignator.OfKeyword Keyword.Flying, KeywordDesignator.OfKeyword Keyword.FirstStrike, KeywordDesignator.OfFamily KeywordFamily.Protection, KeywordDesignator.OfFamily KeywordFamily.Hexproof]
    Spec.assertEqWith s "another keyword" (Foldable.length (heard "as long as a card exiled with ~ has flying, ~ has reach. the same is true for first strike and haste.")) 0
    -- A choice that nothing after it speaks of is the one "last chosen".
    let chosen text = fmap (\e -> case e of Effect.ChoosePermanents _ -> "now"; Effect.ChooseQuality q | ChooseQuality.linked q -> "last"; _ -> "") (heard text >>= effects)
    Spec.assertEqWith s "chosen for later" (chosen "{1}: choose a creature card exiled with ~.") ["last"]
    Spec.assertEqWith s "chosen for now" (chosen "{1}: choose a creature card exiled with ~. you may play that card this turn.") ["now", ""]

  -- CR 107.1, 202.3, 208.1, 700.5.
  Spec.it s "reads amounts of mana spent, and amounts something is described by" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        heard = Ability.parse standing . Text.pack
        clauses a = do
          mode <- case a of
            Ability.Spell m -> Foldable.toList (Modal.modes m)
            Ability.Triggered t -> Foldable.toList (Modal.modes (TriggeredAbility.modal t))
            _ -> []
          Foldable.toList (Mode.clauses mode)
        effects = Foldable.concatMap (Foldable.toList . Clause.effects) . clauses
    Foldable.for_
      [ "~ deals X damage to each creature, where X is the number of colors of mana spent to cast ~.",
        "Counter target spell. Draw cards equal to the amount of mana spent to cast that spell.",
        "Counter target spell if the amount of mana spent to cast that spell was less than its mana value.",
        "Exile target nonland permanent if its mana value is less than or equal to the number of colors of mana spent to cast ~.",
        "Search your library for a card with mana value less than or equal to your devotion to black, reveal it, put it into your hand, then shuffle.",
        "Search your library for up to three land cards. Reveal those cards, put them into your hand, then shuffle.",
        "Search your library for up to X basic land cards, where X is the number of lands you control, reveal them, put them into your hand, then shuffle.",
        "Destroy each creature with power greater than the number of cards in your hand.",
        "Destroy target creature with the greatest power among creatures on the battlefield.",
        "You may cast an instant or sorcery spell from your hand with mana value less than or equal to the number of lands you control without paying its mana cost.",
        "Destroy target creature. If its mana value was 3 or less, you gain 3 life.",
        "Counter target spell. Create an X/X green Ooze creature token, where X is that spell's mana value.",
        "Creatures you control with power less than ~'s power gain trample until end of turn.",
        "Destroy each creature with power greater than or equal to your life total.",
        "Counter target spell if its mana value is less than or equal to the greatest mana value among permanents you control."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "~ isn't a creature as long as your devotion to white is less than five.",
        "Whenever you discard one or more cards, put that many +1/+1 counters on ~.",
        "Whenever one or more nonland cards are milled, draw that many cards.",
        "Whenever one or more creature tokens you control enter, put that many +1/+1 counters on ~.",
        "Whenever ~ deals combat damage to a player, you may cast an artifact spell from your hand with mana value less than or equal to that damage without paying its mana cost.",
        "At the beginning of your end step, draw a card if you control a creature with the greatest power among creatures on the battlefield.",
        "At the beginning of your end step, if your life total is greater than your starting life total, draw a card.",
        "{T}: Destroy each nonland permanent with mana value equal to the number of charge counters on ~.",
        "Remove three charge counters from ~ and sacrifice it: Draw two cards.",
        "Remove two +1/+1 counters from among creatures you control: Draw a card.",
        "Remove three counters from among artifacts you control: Draw a card.",
        "Remove one or more +1/+1 counters from among creatures you control: Draw a card.",
        "{T}: Gain control of target creature with power less than or equal to the number of charge counters on ~."
      ]
      (wanting standing)
    -- The number is worked out before what it describes changes.
    Spec.assertEqWith
      s
      "worked out first"
      (fmap (\e -> case e of Effect.BindAmount _ -> True; _ -> False) (Foldable.concatMap effects (Ability.parse Scope.empty (Text.pack "destroy each creature with power greater than the number of cards in your hand."))))
      [True, False]
    -- What is so otherwise is the opposite, of the same two numbers.
    let compared text = fmap (Maybe.mapMaybe (\c -> case Clause.condition c of Just (Condition.Compares k) -> Just (Compares.comparison k, Compares.threshold k); _ -> Nothing) . clauses) (heard text)
        against = Quantity.InSlot (SlotName.MkSlotName (Text.pack "against"))
    Spec.assertEqWith
      s
      "otherwise"
      (compared "whenever another creature you control enters, put a +1/+1 counter on that creature if its power is less than ~'s power. otherwise, put a +1/+1 counter on ~.")
      [[(Comparison.LessThan, against), (Comparison.AtLeast, against)]]
    Spec.assertEqWith s "in a quoted ability" (Foldable.length (heard "angels you control have \"{t}: destroy target creature with power less than ~'s power.\"")) 1
    -- The one spell named, not the token made since.
    Spec.assertEqWith s "that spell's" (Foldable.length (heard "whenever you cast a noncreature spell, create an x/x blue shark creature token with flying, where x is that spell's mana value.")) 1
    -- How many cards were discarded, and how many permanents entered.
    let drawn text = do
          a <- heard text
          Effect.Draw d <- effects a
          [Draw.quantity d]
    Spec.assertEqWith s "that many cards" (drawn "whenever you discard one or more cards, draw that many cards.") [Quantity.InSlot Target.thatMuchSlot]
    Spec.assertEqWith s "that many creatures" (drawn "whenever one or more creatures you control enter, draw that many cards.") [Quantity.BoundCount Target.becameSlot]
    -- CR 601.2c, 601.2h: a target is chosen before the cost says how many.
    Spec.assertEqWith s "removed this way" (Foldable.length (heard "{t}, remove one or more +1/+1 counters from ~: gain control of target creature with power less than or equal to the number of +1/+1 counters removed this way.")) 0
    -- No filter reads the cards in a hand but as an amount worked out for it, which
    -- a rule on attacking holds.
    Spec.assertEqWith s "a rule on attacking" (Foldable.length (heard "creatures with power greater than the number of cards in your hand can't attack.")) 1
    Spec.assertEqWith s "a change to them" (Foldable.length (heard "creatures with power greater than the number of cards in your hand have haste.")) 0

  Spec.it s "reads conditions on what a player has or did, and on what was dealt with before" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        clauses scope text = do
          a <- Ability.parse scope (Text.pack text)
          m <- case a of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
        named = SlotName.MkSlotName . Text.pack
    Foldable.for_
      [ "If an opponent has more cards in hand than you, draw two cards.",
        "If a player has more life than each other player, draw a card.",
        "If an opponent controls at least two more creatures than you, draw a card.",
        "If you control an artifact and an enchantment, draw a card.",
        "If you've cast both a red spell and a blue spell this turn, draw a card.",
        "If you control five or more lands with different names, draw a card.",
        "If you have less life than an opponent, you gain 6 life.",
        "Destroy target creature if it has mana value 2 or less.",
        "Destroy target creature. If it wasn't attacking, its controller draws a card.",
        "Return target creature card from your graveyard to your hand. If it's a Zombie card, draw a card.",
        "Draw a card if you control a creature. If you don't control a creature, scry 1."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "At the beginning of each opponent's upkeep, if that player has two or fewer cards in hand, ~ deals 2 damage to that player.",
        "Whenever ~ attacks, if defending player controls more lands than you, draw a card.",
        "When ~ dies, if it's not a token, draw a card.",
        "Whenever another creature you control enters, if it wasn't cast, draw a card.",
        "Whenever ~ attacks, if it's modified, draw a card.",
        "At the beginning of your upkeep, if your library has no cards in it, you win the game.",
        "{T}: If you control a creature with power 4 or greater, draw a card.",
        "~ gets +2/+0 as long as it isn't attacking or blocking.",
        "~ has flash as long as you control a Desert.",
        "As long as the top card of your library is a creature card, ~ gets +3/+3."
      ]
      (wanting standing)
    -- What an "if" says is on the battlefield must be there (CR 113.6b).
    let checked = do
          a <- Ability.parse standing (Text.pack "at the beginning of your upkeep, if ~ is on the battlefield, draw a card.")
          case a of Ability.Triggered t -> [TriggeredAbility.intervening t]; _ -> []
        present = Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone Filter.IsSource))
    Spec.assertEqWith s "on the battlefield" checked [Just present]
    -- The land entered, but the creature is the target.
    let kept e = case e of
          Effect.DoesNotUntapNext d -> [DoesNotUntapNext.ref d]
          _ -> []
    Spec.assertEqWith s "that land and that creature" (Foldable.concatMap (Foldable.concatMap kept . Clause.effects) (clauses standing "whenever a land you control enters, tap target creature an opponent controls. if that land is an island, that creature doesn't untap during its controller's next untap step.")) [ObjectRef.InSlot (named "target")]
    -- CR 608.2c: what is drawn changes no answer.
    let asked e = case e of
          Effect.BindAmount _ -> True
          _ -> False
    Spec.assertEqWith s "asked once" (Foldable.length (filter (Foldable.any asked . Clause.effects) (clauses Scope.empty "draw a card if you control a creature. if you don't control a creature, scry 1."))) 1
    -- Another ability is about the tokens, which this one does not say (CR 607.2c).
    Spec.assertEqWith s "tokens another ability is about" (Foldable.length (Ability.parse standing {Scope.tokened = True} (Text.pack "at the beginning of your upkeep, create a 1/1 green saproling creature token."))) 0

  Spec.it s "reads \"that creature\", \"that card\" and \"that player\" for what was dealt with before" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        aura = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Enchantment), Scope.bearer = Set.singleton (Filter.HasCardType CardType.Creature)}
        effects scope text = do
          a <- Ability.parse scope (Text.pack text)
          m <- case a of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          Foldable.concatMap (Foldable.toList . Mode.allEffects) (Modal.modes m)
        named = SlotName.MkSlotName . Text.pack
    Foldable.for_
      [ "Return target creature to its owner's hand. Create X 1/1 green Saproling creature tokens, where X is that creature's mana value.",
        "~ deals 3 damage to target player or planeswalker. That player or that planeswalker's controller discards two cards.",
        "Counter target spell unless its controller pays {3}. That player discards a card.",
        "Destroy target land, then ~ deals damage to that land's controller equal to the number of land cards in that player's graveyard.",
        "For each creature target player controls, create a token that's a copy of that creature.",
        "Sacrifice a creature. When you do, all creatures get -X/-X until end of turn, where X is the sacrificed creature's toughness."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "Whenever ~ becomes the target of a spell or ability an opponent controls, counter that spell or ability unless its controller pays {2}.",
        "Whenever ~ becomes the target of a spell or ability an opponent controls, destroy target nonland permanent that player controls.",
        "Whenever a creature with a fungus counter on it dies, create a 1/1 green Saproling creature token for each fungus counter on that creature.",
        "Whenever a creature you control with a counter on it dies, you may return another target permanent card with mana value less than or equal to the number of counters on that creature from your graveyard to your hand.",
        "Whenever you cast a creature spell, that creature enters with an additional +1/+1 counter on it.",
        "Whenever you discard a card, exile that card from your graveyard.",
        "When ~ becomes monstrous, it deals damage to each opponent equal to the number of cards in that player's hand.",
        "As long as you control exactly one creature, that creature gets +3/+3 and has lifelink.",
        "Whenever ~ becomes unattached from a permanent, destroy that permanent."
      ]
      (wanting standing)
    -- The creature the spell or ability targets, not the spell or ability.
    let gained e = case e of
          Effect.GainControl g -> [GainControl.ref g]
          _ -> []
    Spec.assertEqWith s "that creature" (Foldable.concatMap gained (effects aura "whenever enchanted creature becomes the target of a spell or ability, that spell or ability's controller gains control of that creature.")) [ObjectRef.InSlot (named "became")]
    -- The creature chosen, not the card revealed.
    let dealt e = case e of
          Effect.DealDamage d -> fmap DamagePart.ref (Foldable.toList (DealDamage.parts d))
          _ -> []
    Spec.assertEqWith s "that card and that creature" (Foldable.concatMap dealt (effects Scope.empty "choose target attacking creature. reveal the top card of your library. ~ deals damage equal to that card's mana value to that creature.")) [ObjectRef.InSlot (named "target")]
    -- Another than the card the creature became, which ~ is not.
    let others = do
          a <- Ability.parse standing (Text.pack "whenever a creature you control dies, you may return another target permanent card from your graveyard to your hand.")
          m <- case a of Ability.Triggered t -> Foldable.toList (Modal.modes (TriggeredAbility.modal t)); _ -> []
          Foldable.concatMap (foldMap (\f -> case f of Filter.And fs -> filter (\x -> case x of Filter.Not _ -> True; _ -> False) fs; _ -> []) . TargetSlot.filter) (Mode.targetSlots m)
    Spec.assertEqWith s "another card" others [Filter.Not (Filter.IsBound (named "became"))]
    -- CR 608.2f: the copies are made at once.
    let copied e = case e of
          Effect.CreateCopy _ -> [True]
          Effect.ForEach _ -> [False]
          _ -> []
    Spec.assertEqWith s "copies at once" (Foldable.concatMap copied (effects Scope.empty "for each creature you control, create a token that's a copy of that creature.")) [True]
    -- What must be sacrificed may not be there to be.
    let duties = do
          a <- Ability.parse Scope.empty (Text.pack "sacrifice a creature. when you do, draw a card.")
          m <- case a of Ability.Spell m -> Foldable.toList (Modal.modes m); _ -> []
          Foldable.concatMap (Maybe.mapMaybe (fmap PayGate.obligation . Clause.payGate) . pure) (Mode.clauses m)
    Spec.assertEqWith s "when you do" duties [PayObligation.Mandatory]
    -- Fiery Annihilation's ruling: not where that creature is an illegal target.
    Spec.assertEqWith s "attached to another target" (Foldable.length (Ability.parse Scope.empty (Text.pack "~ deals 5 damage to target creature. exile up to one target equipment attached to that creature."))) 0

  -- CR 303.4b: what an Aura says of its host, and "enchanted" as a
  -- description of another.
  Spec.it s "reads what an Aura says of what it enchants, and what else is enchanted" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        aura = Scope.empty {Scope.permanent = True, Scope.kinds = Set.fromList [Filter.HasCardType CardType.Enchantment, Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)], Scope.bearer = Set.singleton (Filter.HasCardType CardType.Creature), Scope.host = [Text.pack "enchanted creature"]}
        curse = Scope.empty {Scope.permanent = True, Scope.kinds = Set.fromList [Filter.HasCardType CardType.Enchantment, Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)]}
        enchanted = Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))
        kinds = Filter.HasCardType
    Foldable.for_
      [ "Destroy target enchanted permanent.",
        "Destroy target enchanted creature or enchantment creature.",
        "Destroy target creature that isn't enchanted.",
        "Counter target spell unless its controller pays {2}. If they do, surveil 2."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "Whenever an enchanted creature dies, draw a card.",
        "Creatures you control that are enchanted get +1/+1 and have first strike.",
        "Creature tokens you control that are enchanted or equipped get +1/+1.",
        "Whenever a creature you control that's enchanted by an Aura you control attacks, draw a card.",
        "~ can't be blocked by enchanted creatures or enchantment creatures."
      ]
      (wanting standing)
    Foldable.for_
      [ "At the beginning of the end step, if enchanted creature's power is 4 or greater, destroy ~.",
        "When ~ enters, if enchanted creature is red, tap it.",
        "When ~ enters, if enchanted creature has toxic, that creature gains hexproof until end of turn.",
        "As long as enchanted creature isn't legendary, it gets +2/+2.",
        "As long as enchanted creature is face down, it can't be turned face up.",
        "Enchanted creature can't be enchanted by other Auras.",
        "Enchanted creature can't be sacrificed.",
        "Enchanted creature can't transform.",
        "Enchanted creature can't become untapped and can't have counters put on it.",
        "Enchanted creature can't attack, block, or crew Vehicles.",
        "Enchanted creature can't attack or block unless its controller pays {3}.",
        "Whenever enchanted creature attacks or blocks, its controller loses 3 life.",
        "Sacrifice enchanted creature: Draw a card.",
        "{U}{U}: Shuffle enchanted creature into its owner's library.",
        "When ~ enters, suspect enchanted creature.",
        "~ and enchanted creature each get +2/+2 and have flying.",
        "Enchanted creature can't attack or block. Its activated abilities can't be activated.",
        "As long as enchanted creature is white or blue, it has flying.",
        "Whenever enchanted creature deals combat damage to a creature, tap the other creature.",
        "When ~ enters, if enchanted creature is red, ~ gains \"Enchanted creature loses flying.\"",
        "When enchanted creature dies, return ~ to the battlefield transformed under your control attached to target player."
      ]
      (wanting aura)
    Foldable.for_
      [ "Whenever enchanted player draws a card, they lose 2 life and you gain 2 life.",
        "Whenever a creature deals combat damage to enchanted player, put a +1/+1 counter on that creature.",
        "Creatures attacking enchanted player have trample.",
        "Enchanted player can't draw cards.",
        "At the beginning of your upkeep, enchanted player loses 1 life.",
        "When enchanted player loses the game, draw a card.",
        "Noncreature spells you cast that target enchanted player cost {1} less to cast.",
        "Whenever enchanted player is attacked, you draw two cards. Each opponent attacking that player does the same.",
        "Whenever a player attacks enchanted player with one or more creatures, that attacking player may pay {2}. If the player does, they draw a card."
      ]
      (wanting curse)
    -- Each half is a creature, not a creature that is one or the other twice over.
    let aimed text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          foldMap (pure . TargetSlot.filter) (Mode.targetSlots mode)
    Spec.assertEqWith s "enchanted or an enchantment" (aimed "destroy target enchanted creature or enchantment creature.") [Just (Filter.Or [Filter.And [enchanted, kinds CardType.Creature], Filter.And [kinds CardType.Enchantment, kinds CardType.Creature]])]
    -- Other than what gets it, and other than the source where that is one.
    let counted scope text = do
          Ability.Static x <- Ability.parse scope (Text.pack text)
          Modification.ModifyPowerToughness m <- foldMap (Foldable.toList . StaticAbility.modifications) (Static.changes x)
          Quantity.Count n <- [ModifyPowerToughness.power m]
          case Count.Type.filter n of
            Filter.And fs -> filter (\f -> case f of Filter.Not _ -> True; _ -> False) fs
            _ -> []
    Spec.assertEqWith s "each other Sliver" (counted standing "all slivers get +1/+1 for each other sliver on the battlefield.") [Filter.Not Filter.IsEvaluated]
    Spec.assertEqWith s "each other creature" (counted aura "enchanted creature gets +1/+1 for each other creature you control.") [Filter.Not Filter.IsEvaluated]
    Spec.assertEqWith s "each other enchantment" (counted aura "enchanted creature gets +1/+1 for each other enchantment you control.") [Filter.Not Filter.IsSource]
    -- Whichever of the two it did, one of them binds it.
    let losers = do
          Ability.Triggered t <- Ability.parse aura (Text.pack "whenever enchanted creature attacks or blocks, its controller loses 3 life.")
          Effect.LoseLife l <- Foldable.concatMap (Foldable.toList . Mode.allEffects) (Modal.modes (TriggeredAbility.modal t))
          [LifeLoss.player l]
    Spec.assertEqWith s "its controller" losers [PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (fmap (SlotName.MkSlotName . Text.pack) ("thatAttackingCreature" NonEmpty.:| ["thatBlocker"]))]
    -- One offer, which both sentences ask about (CR 118.12a).
    let offers = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack "counter target spell unless its controller pays {2}. if they do, surveil 2.")
          Foldable.concatMap (fmap (fmap PayGate.offeredAt . Clause.payGate) . Foldable.toList . Mode.clauses) (Modal.modes m)
    Spec.assertEqWith s "paid once" offers [Just Nothing, Just (Just (ClauseIndex.MkClauseIndex 0))]
    -- Who is meant, where another player or permanent is nearer.
    let said scope text = do
          Ability.Triggered t <- Ability.parse scope (Text.pack text)
          Foldable.concatMap (Foldable.toList . Mode.allEffects) (Modal.modes (TriggeredAbility.modal t))
        drawers = do
          Effect.Draw d <- said standing "whenever a creature deals combat damage to one of your opponents, its controller may pay 1 life. if they do, they draw a card."
          [Draw.player d]
    Spec.assertEqWith s "they who paid draw" drawers [PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "thatDamager"))]
    -- CR 701.24d: the library is its owner's though the Aura is gone.
    let libraries = do
          Effect.ShuffleIntoLibrary l <- said aura "when ~ enters, shuffle enchanted creature into its owner's library."
          [ShuffleIntoLibrary.library l]
    Spec.assertEqWith s "the host's owner's library" libraries [Just (PlayerRef.HolderOfBound Holder.Owner Hop.Host Target.selfSlot)]
    -- CR 608.2h: the host it had is copied.
    let copied = do
          Effect.CreateCopy c <- said aura "when ~ enters, create a token that's a copy of enchanted creature."
          [CreateCopy.original c]
    Spec.assertEqWith s "a copy of the host" copied [CopyOriginal.OfObject (ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False))]
    -- What an instruction says of the host's controller it does not know of a
    -- host that has left, so it is not read.
    Spec.assertEqWith s "the host's controller" (Foldable.length (said aura "when ~ enters, ~ deals 2 damage to enchanted creature's controller.")) 0
    -- Targets are chosen before the slot dealing the damage is filled (CR 601.2c).
    let others = do
          Ability.Triggered t <- Ability.parse aura (Text.pack "when ~ enters, enchanted creature deals damage equal to its power to any other target.")
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          foldMap (pure . TargetSlot.filter) (Mode.targetSlots mode)
    Spec.assertEqWith s "any other target" others [Just (Filter.Not (Filter.HasAttached Filter.IsSource))]
    -- Doubled, it is several tokens (CR 614.1a).
    let suspected = do
          Effect.ForEach f <- said standing "when ~ enters, create a 2/1 black skeleton creature token and suspect it."
          Foldable.toList (ForEach.body f)
    Spec.assertEqWith s "each token is suspected" (Foldable.length suspected) 1
    -- A price reckoned from the permanent, which is no fixed one.
    let bases = do
          Ability.Triggered t <- Ability.parse standing (Text.pack "at the beginning of your upkeep, sacrifice ~ unless you pay its mana cost.")
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          fmap (fmap CostBasis.slot . (PayGate.basis Monad.<=< Clause.payGate)) (Foldable.toList (Mode.clauses mode))
    Spec.assertEqWith s "its mana cost" bases [Just Target.selfSlot]

  -- CR 608.2d: what a player chooses who is not the ability's controller.
  Spec.it s "reads triggers on what you do, and states" $ do
    Foldable.for_
      [ "Whenever you investigate, draw a card.",
        "Whenever you investigate for the first time each turn, draw a card.",
        "Whenever you forage, draw a card.",
        "Whenever you waterbend, earthbend, firebend, or airbend, draw a card.",
        "Whenever you become the monarch, draw a card.",
        "Whenever you manifest dread, draw a card.",
        "Whenever you choose a creature as your Ring-bearer, draw a card.",
        "Whenever you get one or more {E}, draw a card.",
        "Whenever you pay life, draw a card.",
        "Whenever you create a token, draw a card.",
        "Whenever you create one or more creature tokens, draw a card.",
        "Whenever you create or sacrifice a token, draw a card.",
        "Whenever you put a +1/+1 counter on a creature you control, draw a card.",
        "Whenever you turn a permanent face up, draw a card.",
        "Whenever you tap an untapped creature an opponent controls, draw a card.",
        "Whenever you tap one or more untapped creatures your opponents control, draw a card.",
        "Whenever you play an Island, draw a card.",
        "Whenever you play a card, draw a card.",
        "Whenever you play a land from exile or cast a spell from exile, draw a card.",
        "Whenever you put a name sticker on a creature, draw a card.",
        "Whenever you become the target of a spell, draw a card.",
        "Whenever two or more creatures you control attack a player, draw a card.",
        "Whenever two or more creatures attack, draw a card.",
        "Whenever you attack with creatures with total power 6 or greater, draw a card.",
        "Whenever you cast a spell that has convoke, draw a card.",
        "Whenever you cast a spell that's both red and white, draw a card.",
        "Whenever you cast an instant or sorcery spell with a single target, draw a card.",
        "Whenever you cast a creature spell from your library, draw a card.",
        "Whenever a player casts a spell from their hand, draw a card.",
        "Whenever an opponent draws a card except the first one they draw in each of their draw steps, draw a card.",
        "When you draw your third card in a turn, draw a card.",
        "When you control a Dwarf, sacrifice ~.",
        "When you have 10 or less life, sacrifice ~.",
        "When no creatures are on the battlefield, sacrifice ~.",
        "When you control no other artifacts, sacrifice ~.",
        "Whenever you pay ~'s cumulative upkeep, draw a card.",
        "Whenever you gain control of ~ from another player, draw a card.",
        "When you cast or cycle ~, draw a card.",
        "Whenever you play a legendary land or cast a legendary spell, draw a card."
      ]
      (\text -> inWording Scope.empty {Scope.wanted = Just (Text.toLower (Text.pack text))} text)

    let partnered = Text.pack "Partner with gorm the great"
        citing = Scope.empty {Scope.cited = [Text.pack "Gorm the Great"]}
    Spec.assertEqWith s "partner with" (Foldable.concatMap (Ability.render (Text.pack Reference.self) citing) (Ability.parse citing (Text.toLower partnered))) [partnered]
    let waits text = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack text)
          [TriggeredAbility.condition t]
        counters text = do
          TriggerCondition.CountersChange t <- waits text
          [CounterTrigger.grouping t]
        entered text = do
          TriggerCondition.Enters t <- waits text
          [(EntersTrigger.batching t, EntersTrigger.created t)]
    -- Each counter is an event of its own.
    Spec.assertEqWith s "each counter" (counters "whenever you put a +1/+1 counter on a creature, draw a card.") [CounterGrouping.EachCounter]
    -- CR 111.13: a copy of a permanent spell becomes a token, which no one creates.
    Spec.assertEqWith s "created" (Foldable.concatMap entered ["whenever you create a token, draw a card.", "whenever you create one or more tokens, draw a card."]) [(Batching.EachOccurrence, True), (Batching.OneOrMore, True)]
    -- An Island is a land (CR 205.3i), and a creature is none.
    Spec.assertEqWith s "played" (Foldable.length (Foldable.concatMap waits ["whenever you play an island, draw a card.", "whenever you play a creature, draw a card."])) 1
    -- "No other" leaves this one out.
    let others = do
          TriggerCondition.StateIs t <- waits "when you control no other artifacts, sacrifice ~."
          Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- [StateTrigger.condition t]
          [Foldable.elem (Filter.Not Filter.IsSource) (Noun.conjuncts (Count.filter n))]
    Spec.assertEqWith s "no other" others [True]
    -- What becomes tapped some other way is not what you tapped (CR 701.26a).
    let tapped = do
          TriggerCondition.BecomesTapState t <- waits "whenever you tap an untapped creature an opponent controls, draw a card."
          [BecomesTapState.tapper t]
    Spec.assertEqWith s "you tap" tapped [Just PlayerRelation.You]

  Spec.it s "reads hand sizes, changed targets, countered abilities and opening hands" $ do
    Foldable.traverse_
      (inWording Scope.empty)
      [ "Players have no maximum hand size.",
        "Your maximum hand size is reduced by four.",
        "Each opponent's maximum hand size is reduced by one.",
        "Your maximum hand size is twenty.",
        "Change the target of target spell with a single target.",
        "Change the target of target spell or ability with a single target.",
        "Change the target of target spell that targets only a single creature.",
        "Change the target of target spell that targets only ~ to ~.",
        "You may choose new targets for target spell or ability.",
        "Counter target activated ability.",
        "Counter target activated or triggered ability.",
        "Counter target spell or ability.",
        "Counter target activated ability, triggered ability, or legendary spell.",
        "Counter target triggered ability you don't control.",
        "If ~ is in your opening hand, you may begin the game with it on the battlefield.",
        "You may reveal ~ from your opening hand. If you do, at the beginning of the first upkeep, each opponent loses 3 life.",
        "~ escapes with a +1/+1 counter on it.",
        "Counter target spell that targets a creature you control.",
        "Counter target spell or ability that targets you or a creature you control.",
        "Counter target spell. If that spell is countered this way, put it on top of its owner's library instead of into that player's graveyard.",
        "Counter target spell. If that spell is countered this way, put it on the bottom of its owner's library instead of into that player's graveyard.",
        "Counter target spell. If that spell is countered this way, put that card on your choice of the top or bottom of its owner's library instead of into that player's graveyard.",
        "Whenever ~ attacks or becomes the target of a spell, draw a card.",
        "Whenever a creature you control becomes the target of an instant or sorcery spell, that creature gets +3/+3 until end of turn.",
        "Whenever you cast a spell that targets an opponent or a creature an opponent controls, draw a card."
      ]
    let rare text = inWording Scope.empty {Scope.wanted = Just (Text.toLower (Text.pack text))} text
    rare "Counter target spell, activated ability, or triggered ability."
    rare "As long as ~ is paired with another creature, both creatures have flying."
    let changes text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          Effect.ChangeTargets c <- Reflexive.instructions m
          [ChangeTargets.count c]
        beginnings text = do
          Ability.Opening h <- Ability.parse Scope.empty (Text.pack text)
          [Foldable.length (HandAction.effects h)]
    -- CR 115.9c: what targets ~ alone may do so more than once.
    Spec.assertEqWith s "how many change" (Foldable.concatMap changes ["change the target of target spell with a single target.", "change the target of target spell that targets only ~."]) [ChangeCount.Every, ChangeCount.EveryAlike]
    -- CR 103.6b: it is revealed, then what follows is done.
    Spec.assertEqWith s "revealed and done" (beginnings "you may reveal ~ from your opening hand. if you do, at the beginning of the first upkeep, each opponent loses 3 life.") [2]
    -- Once the game has begun the next upkeep is "the next".
    Spec.assertEqWith s "the first upkeep" (Foldable.length (Ability.parse Scope.empty (Text.pack "at the beginning of the first upkeep, draw a card."))) 0
    -- CR 109.2: a creature a spell targets is on the battlefield.
    let aimed text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          mode <- Foldable.toList (Modal.modes m)
          fmap TargetSlot.filter (Map.elems (Mode.targetSlots mode))
    Spec.assertEqWith s "targets a creature" (aimed "counter target spell that targets a creature.") [Just (Filter.TargetsMatching (Filter.And [Filter.IsInZone Zone.Battlefield, Filter.HasCardType CardType.Creature]))]
    let isTriggered f = case f of
          Just (Filter.Not (Filter.IsActivatedAbility _)) -> True
          _ -> False
    Spec.assertEqWith s "a triggered ability" (fmap isTriggered (aimed "counter target triggered ability.")) [True]
    -- CR 702.138c: only where it was cast for its escape cost.
    let escapes = do
          Ability.Entering r <- Ability.parse Scope.empty (Text.pack "~ escapes with a +1/+1 counter on it.")
          [Maybe.isJust (PrintedReplacement.condition r)]
    Spec.assertEqWith s "escapes" escapes [True]

  Spec.it s "reads cards returned to a hand or the battlefield" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        aura = permanent {Scope.kinds = Set.fromList [Filter.HasCardType CardType.Enchantment, Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)], Scope.host = [Text.pack "enchanted creature"]}
    Foldable.traverse_
      (inWording permanent)
      [ "Return target creature you own to your hand.",
        "Return one or two target creatures you own to your hand.",
        "You may return a nonland permanent you own to your hand.",
        "{T}: Return two target cards from an opponent's graveyard to their hand.",
        "When ~ dies, return ~ to your hand.",
        "Whenever you surveil, if ~ is in your graveyard, return ~ to your hand.",
        "When ~ leaves the battlefield, return the exiled card to its owner's hand.",
        "When ~ leaves the battlefield, return the exiled cards to their owner's graveyard.",
        "Whenever ~ attacks, you may put a creature card from your hand onto the battlefield tapped and attacking. Return that creature to your hand at the beginning of the next end step.",
        "{4}: Put ~ from your hand onto the battlefield.",
        "Return target creature card from your graveyard to your hand. If you gained life this turn, return that card to the battlefield instead."
      ]
    inWording aura "When enchanted creature dies, return ~ to the battlefield at the beginning of the next end step."
    rare aura "When enchanted creature dies, return that card to the battlefield under its owner's control. Return ~ to the battlefield attached to that creature at the beginning of the next end step."
    Foldable.traverse_
      (rare permanent)
      [ "Return to your hand all creature cards in your graveyard that were put there from the battlefield this turn.",
        "Return to the battlefield target creature card in your graveyard that was put there from the battlefield this turn.",
        "Put onto the battlefield under your control all creature cards in all graveyards that were put there from the battlefield this turn.",
        "Return to their owners' hands all creatures.",
        "Choose target permanent card in your graveyard that was put there from the battlefield this turn. Return it to your hand.",
        "Choose up to four target creature cards in your graveyard. Return them to the battlefield.",
        "Choose target creature card in your graveyard. If that card's mana value is less than or equal to the number of experience counters you have, return it to the battlefield. Otherwise, put it into your hand.",
        "Return target creature card from your graveyard to your hand. Return that card from your graveyard to the battlefield instead if there are seven or more cards in your graveyard.",
        "Whenever a creature an opponent controls dies, you may put that card onto the battlefield under your control.",
        "{T}, Reveal a blue card in your hand: Draw a card.",
        "{1}: Put ~ onto the battlefield from the command zone."
      ]
    let slot = SlotName.MkSlotName . Text.pack
        moves scope text = do
          Ability.Triggered t <- Ability.parse scope (Text.pack text)
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          Effect.MoveToZone m <- Foldable.toList (Clause.effects clause)
          pure m
    -- CR 400.7: the card it became, or the one in the graveyard whose ability it
    -- is.
    Spec.assertEqWith s "died" (fmap MoveToZone.ref (moves permanent "when ~ dies, return ~ to your hand.")) [ObjectRef.InSlot (slot "became")]
    Spec.assertEqWith s "an Aura's host died" (fmap MoveToZone.ref (moves aura "when enchanted creature dies, return ~ to the battlefield.")) [ObjectRef.InSlot (slot "became")]
    Spec.assertEqWith
      s
      "in the graveyard"
      (fmap (\m -> (MoveToZone.ref m, MoveToZone.origin m)) (moves permanent "whenever you surveil, if ~ is in your graveyard, return ~ to your hand."))
      [(ObjectRef.InSlot (slot "self"), Just Zone.Graveyard)]
    let unread scope text = Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse scope (Text.pack text))) 0
    -- What another player may own goes to its owner's hand (CR 400.3).
    unread permanent "return target creature you control to your hand."
    unread permanent "return target creature card from a graveyard to its owner's hand. if you gained life this turn, put that card into your hand instead."
    -- What the granter of an ability exiled, which another pile holds.
    unread permanent {Scope.quoted = True} "when ~ leaves the battlefield, return the exiled card to its owner's graveyard."

  Spec.it s "reads the rest of what returns cards to a hand or the battlefield" $ do
    let creature = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        unread scope text = Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse scope (Text.pack text))) 0
        announcing scope = scope {Scope.known = Scope.Announced}
    Foldable.traverse_
      (inWording creature)
      [ "When ~ attacks, exile it at end of combat, then return it to the battlefield transformed under your control.",
        "When you sacrifice ~, return it to the battlefield transformed under its owner's control at the beginning of the next end step.",
        "When ~ enters, you may exile up to three other target creatures from the battlefield and/or creature cards from graveyards.",
        "When ~ attacks, exile up to one other target creature from the battlefield or creature card from a graveyard.",
        "Activated abilities of creature cards in your graveyard cost {1} less to activate.",
        "~'s power and toughness are each equal to the number of other creature cards in your graveyard."
      ]
    inWording (announcing creature) "When ~ is turned face up, exile up to X other target creatures from the battlefield and/or creature cards from graveyards."
    Foldable.traverse_
      (rare creature)
      [ "When you discard ~, return it to your hand.",
        "When a spell or ability an opponent controls causes you to discard ~, return it to your hand.",
        "When ~ is put into your graveyard from your library, you may put it onto the battlefield.",
        "When ~ is put into your graveyard from the battlefield, put it into your library third from the top.",
        "Whenever ~ deals combat damage to a player, you may return to your hand all creature cards that were put into your graveyard from the battlefield this turn.",
        "Whenever ~ deals combat damage to a player, return to your hand target creature or planeswalker card in your graveyard that wasn't put there this combat.",
        "When ~ exploits a creature, return to their owners' hands all creatures your opponents control with toughness less than the exploited creature's toughness.",
        "Whenever ~ dies or another artifact you control is put into a graveyard from the battlefield, return to your hand target artifact card in your graveyard with lesser mana value.",
        "Activated abilities of cards in your graveyard cost {2} less to activate. This effect can't reduce the mana in that ability's activation cost to less than one mana."
      ]
    Foldable.traverse_
      (rare Scope.empty)
      [ "Return to your hand all cards in your graveyard that you cycled or discarded this turn.",
        "Return up to three target creature cards of the creature type of your choice from your graveyard to your hand.",
        "Search your library for a creature or land card and reveal it. Put it onto the battlefield tapped if it's a land card. Otherwise, put it into your hand. Then shuffle.",
        "Search your library for an artifact card and reveal it. Put it onto the battlefield if its mana value is 2 or less. Otherwise, put it into your hand. If you search your library this way, shuffle.",
        "Choose three target creature cards in your graveyard. Return two of them at random to the battlefield and put the other on the bottom of your library.",
        "Choose up to two target creature cards in your graveyard. An opponent chooses one of them. Return that card to your hand. Return the other to the battlefield under your control. It gains haste.",
        "Choose up to four target cards in your graveyard. An opponent chooses two of them. Leave the chosen cards in your graveyard and put the rest into your hand."
      ]
    -- What is said to be done then speaks of what came before it.
    rare Scope.empty "You may put a nonwhite creature card from your hand onto the battlefield. At the beginning of the next end step, return that creature to your hand."
    rare (announcing Scope.empty) "Return X target creatures of the creature type of your choice to their owner's hand."
    -- CR 607.1d: the card is the one the instruction before exiled, so there is none
    -- without one.
    let copied before = "whenever another nontoken creature you control dies, " <> before <> "create a token that's a copy of that creature, except it has \"when ~ leaves the battlefield, return the exiled card to its owner's graveyard.\""
        links = do
          Ability.Triggered t <- Ability.parse creature (Text.pack (copied "exile it. if you do, "))
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          e <- Foldable.toList (Clause.effects clause)
          case e of
            Effect.MoveToZone m -> [MoveToZone.slot m]
            Effect.CreateCopy c -> [CreateCopy.linkExiled c]
            _ -> []
    Spec.assertEqWith s "linked" links (replicate 2 (Just (SlotName.MkSlotName (Text.pack "exiled"))))
    unread creature (copied "")
    -- A graveyard that is not yours has no "your hand" for its cards.
    unread Scope.empty "return two target cards from an opponent's graveyard to their hand. an opponent chooses one of them. return that card to your hand."
    -- "With a memory counter on it" says how it is exiled, not which card it is.
    unread creature "at the beginning of your end step, exile up to one target legendary creature card from a graveyard with a memory counter on it."
    -- A spell has no "other".
    unread Scope.empty "exile up to three other target creatures from the battlefield and/or creature cards from graveyards."

  -- CR 601.3, CR 608.2g, CR 611.2a.
  Spec.it s "reads what may be cast, whence, how long and for what" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        top = "Exile the top card of your library. "
        shown = "Target opponent reveals their hand. You may cast an instant or sorcery spell from among those cards without paying its mana cost."
    Foldable.traverse_
      (rare Scope.empty)
      [ top <> "Until your next turn, you may cast it if it's an instant or sorcery spell.",
        top <> "Until your next end step, you may play that card.",
        top <> "Until end of combat on your next turn, you may play that card.",
        top <> "During your next turn, you may play that card.",
        top <> "Until end of turn, you may cast that card and you may spend mana as though it were mana of any color to cast that spell.",
        top <> "You may cast that card. If you don't, ~ deals 2 damage to each opponent.",
        "Exile the top three cards of your library. You may play them this turn without paying their mana costs.",
        "Exile the top three cards of your library. You may play up to two of those cards until the end of your next turn.",
        "Exile the top three cards of your library. Until end of turn, you may cast noncreature spells from among those cards without paying their mana costs.",
        "Each opponent exiles the top card of their library. You may cast up to two spells from among cards exiled this way without paying their mana costs.",
        "Each opponent exiles cards from the top of their library until they exile a nonland card. You may cast any number of spells from among those nonland cards without paying their mana costs.",
        "Exile cards from the top of your library until you exile a nonland card. You may cast that card by discarding a card rather than paying its mana cost.",
        "Exile cards from the top of your library until you exile a nonland card. You may cast that card by paying an amount of {E} equal to its mana value rather than paying its mana cost.",
        "Look at the top six cards of your library. You may cast a spell from among them with mana value less than or equal to the greatest power among creatures you control without paying its mana cost. Put the rest on the bottom of your library in a random order.",
        "Look at the top four cards of your library. You may exile a creature card from among them. Put the rest on the bottom of your library in a random order. Until end of turn, you may cast the exiled card without paying its mana cost.",
        "Exile target nonland permanent. You may cast that card for as long as it remains exiled, and you may spend colorless mana as though it were mana of any color to cast that spell.",
        "Counter target spell. If that spell is countered this way, exile it instead of putting it into its owner's graveyard. You may cast that card without paying its mana cost for as long as it remains exiled.",
        "Counter target spell. You may cast a creature spell from your graveyard with mana value less than or equal to that spell's mana value without paying its mana cost.",
        shown,
        "You may play target Elemental card from your graveyard without paying its mana cost.",
        "Until end of turn, you may cast target sorcery card from your graveyard without paying its mana cost. If that spell would be put into your graveyard, exile it instead.",
        "You may cast target instant or sorcery card from a graveyard, and mana of any type can be spent to cast that spell.",
        "Until end of turn, you may cast spells from your hand without paying their mana costs."
      ]
    Foldable.traverse_
      (rare permanent)
      [ "Whenever ~ attacks, exile the top card of your library. During any turn you attacked with three or more creatures, you may play that card.",
        "Whenever ~ attacks, until end of turn, you may play a card exiled with ~.",
        "Whenever ~ dies, you may cast a card exiled with ~ without paying its mana cost.",
        "When ~ enters, exile the top card of your library. You may play that card for as long as you control ~.",
        "When ~ enters, for each opponent, you may cast up to one target instant or sorcery card from that player's graveyard without paying its mana cost. If a spell cast this way would be put into a graveyard, exile it instead.",
        "Whenever ~ deals combat damage to a player, you may cast a creature spell from that player's graveyard this turn, and you may spend mana as though it were mana of any color to cast that spell.",
        "{T}: You may cast a creature spell from your graveyard this turn.",
        "Any player may cast creature spells with mana value 3 or less without paying their mana costs and as though they had flash.",
        "You may cast creature spells by paying {E} rather than paying their mana costs. If you cast a spell this way, you may cast it as though it had flash.",
        "Once during each of your turns, you may cast a spell from your hand by paying life equal to its mana value rather than paying its mana cost.",
        "Once each turn, you may pay {0} rather than pay the mana cost for a creature spell you cast from exile.",
        "You may collect evidence 10 rather than pay the mana cost for spells you cast.",
        "During your turn, you may cast instant and sorcery spells from your graveyard by paying 1 life in addition to their other costs.",
        "You may cast spells from the top of your library by sacrificing a nonland permanent in addition to paying their other costs.",
        "Once during each of your turns, you may cast a creature spell from your graveyard by exiling three other cards from your graveyard in addition to paying its other costs.",
        "You may cast artifact spells from your graveyard. If you cast a spell this way, that artifact enters with a finality counter on it.",
        "Once during each of your turns, you may cast an instant or sorcery spell from your graveyard. If a spell cast this way would be put into your graveyard, exile it instead.",
        "During your turn, if an opponent lost life this turn, you may play lands and cast spells from among cards exiled with ~.",
        "You may play historic lands and cast historic spells from the top of your library.",
        "You may play Forests from your graveyard.",
        "You may play lands and cast spells from the top of any player's library.",
        "As long as you control a green permanent, you may cast ~ as though it had flash."
      ]
    let slot = SlotName.MkSlotName . Text.pack
        triggers scope text = Maybe.mapMaybe (\a -> case a of Ability.Triggered t -> Just t; _ -> Nothing) (Ability.parse scope (Text.pack text))
        offers scope text = do
          ability <- Ability.parse scope (Text.pack text)
          modal <- case ability of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          clause <- Foldable.toList (Modal.modes modal) >>= Foldable.toList . Mode.clauses
          Maybe.mapMaybe (\e -> case e of Effect.OfferCast o -> Just o; _ -> Nothing) (Foldable.toList (Clause.effects clause))
    -- It triggers where the card is (CR 113.6m).
    Spec.assertEqWith s "from the graveyard" (fmap TriggeredAbility.functionsFrom (triggers permanent "whenever another phoenix you control dies, you may cast ~ from your graveyard.")) [Set.singleton Zone.Graveyard]
    Spec.assertEqWith s "elsewhere" (fmap TriggeredAbility.functionsFrom (triggers permanent "whenever another phoenix you control dies, you may cast target creature card from your graveyard.")) [Set.empty]
    -- "Other" than the spell, which has left the graveyard (CR 601.2a).
    Spec.assertEqWith
      s
      "other cards"
      ( do
          a <- Ability.parse permanent (Text.pack "you may cast creature spells from your graveyard by exiling three other cards from your graveyard in addition to paying their other costs.")
          PlayerEffect.CastFrom c <- fmap PlayerStaticAbility.effect (Maybe.fromMaybe [] (Ability.ruled a))
          CostComponent.MoveCardsFromGraveyard m <- CastFromZone.additionalCosts c
          pure (MoveCardsFromGraveyard.whichCards m)
      )
      [Filter.And []]
    -- One card for each opponent, each of which may be cast.
    Spec.assertEqWith s "one each" (fmap OfferCast.repetition (offers permanent "when ~ enters, for each opponent, you may cast up to one target instant card from that player's graveyard without paying its mana cost.")) [CastRepetition.AnyNumber]
    Spec.assertEqWith s "one" (fmap OfferCast.repetition (offers permanent "when ~ enters, you may cast target instant card from your graveyard without paying its mana cost.")) [CastRepetition.Once]
    -- The card exiled, though the rest have been put elsewhere since.
    Spec.assertEqWith s "the exiled card" (fmap OfferCast.ref (offers Scope.empty "look at the top four cards of your library. exile one of them and put the rest on the bottom of your library in a random order. you may cast the exiled card without paying its mana cost.")) [Just (ObjectRef.InSlot (slot "exiled"))]
    Spec.assertEqWith s "the card just exiled" (fmap OfferCast.ref (offers Scope.empty "exile target creature card from your graveyard. you may cast the exiled card without paying its mana cost.")) [Just (ObjectRef.InSlot (slot "exiled"))]
    -- A quotation is worded as the text wanted has it, and no other way is tried.
    let opened = "until end of turn, target creature gets +1/+0 and gains trample and \"whenever "
        quoted = " deals combat damage to a player, look at that many cards from the top of your library. exile up to one nonland card from among them and put the rest on the bottom of your library in a random order. you may cast the exiled card without paying its mana cost.\""
        flame = Text.pack (opened <> Reference.self <> quoted)
        worded = Ability.parse Scope.empty flame >>= take 1 . Ability.wordings id Scope.empty {Scope.wanted = Just flame}
    Spec.assertEqWith s "a quotation" (fmap Text.toLower worded) [Text.pack (opened <> "this creature" <> quoted)]
    -- Of the spell, not of the card (CR 709.3a).
    Spec.assertEqWith s "asked of the spell" (fmap (CastOffer.restriction . OfferCast.offer) (offers Scope.empty (fmap Char.toLower shown))) [Just (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery])]

  -- CR 608.2g, CR 118.9, CR 707.12.
  Spec.it s "reads what follows a spell cast so, or one not cast" $ do
    let creature = Set.singleton (Filter.HasCardType CardType.Creature)
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = creature}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        until_ = "Exile cards from the top of your library until you exile a nonland card. "
        top = "Exile the top card of your library. "
        life = " If you cast a spell this way, pay life equal to its mana value rather than pay its mana cost."
    Foldable.traverse_
      (rare Scope.empty)
      [ "Exile the top six cards of your library. You may cast up to two sorcery spells from among them without paying their mana costs. Put the exiled cards not cast this way on the bottom of your library in a random order.",
        "Exile the top four cards of your library. You may cast instant and sorcery spells with mana value 3 or less from among them without paying their mana costs. Then put all cards exiled this way that weren't cast into your graveyard.",
        "Target opponent exiles cards from the top of their library until they exile a nonland card. You may cast that card without paying its mana cost. Then put the exiled cards that weren't cast this way on the bottom of that library in a random order.",
        "Target opponent exiles cards from the top of their library until they exile a nonland card. You may cast that card without paying its mana cost. Then that player puts the exiled cards that weren't cast this way on the bottom of their library in a random order.",
        "Reveal cards from the top of your library until you reveal a nonland card. You may cast that card without paying its mana cost. Put all revealed cards not cast this way on the bottom of your library in a random order.",
        "Counter target instant or sorcery spell. Its controller reveals cards from the top of their library until they reveal an instant or sorcery card. That player may cast that card without paying its mana cost. Then the player shuffles.",
        until_ <> "You may cast that card without paying its mana cost if the spell's mana value is less than the number of Mountains you control. If you don't cast that card this way, put it into your hand.",
        until_ <> "You may cast that card without paying its mana cost if the spell's mana value is 3 or less. Otherwise, put it into your hand.",
        top <> "You may cast that card without paying its mana cost if its mana value is odd. If you don't cast it, draw a card.",
        top <> "Create a Treasure token. Then you may cast the exiled card without paying its mana cost. If you don't cast it this way, you may cast it this turn.",
        "Look at the top five cards of your library. Exile one of them face down and put the rest on the bottom of your library in a random order. You may cast the exiled card without paying its mana cost if it's an instant spell. If you don't, put that card into your hand.",
        "Reveal the top card of your library. If it's a creature card, you may cast it without paying its mana cost. If you don't cast it, put it on the bottom of your library.",
        "You may cast a creature spell from your hand without paying its mana cost. If you don't, you may put a land card from your hand onto the battlefield.",
        "Counter target spell. You may cast a spell with equal or lesser mana value from your hand without paying its mana cost.",
        "You may cast an artifact spell from your hand or graveyard by paying life equal to its mana value rather than paying its mana cost.",
        "You may cast up to two instant and/or sorcery spells with total mana value 6 or less from your graveyard and/or hand without paying their mana costs. If those spells would be put into your graveyard, exile them instead.",
        "You may cast an artifact, instant, or sorcery spell from your graveyard. If an instant or sorcery spell cast this way would be put into your graveyard, exile it instead.",
        "Exile target instant or sorcery card from an opponent's graveyard. You may cast it this turn, and mana of any type can be spent to cast that spell. If that spell would be put into a graveyard, exile it instead.",
        "Target opponent exiles the top three cards of their library. You may play those cards this turn." <> life,
        "Target opponent exiles the top three cards of their library. You may play those cards this turn. If you cast a spell this way, mana of any type can be spent to cast it.",
        "Exile the top card of each opponent's library. Until end of turn, you may cast spells from among those exiled cards, and you may spend mana as though it were mana of any color to cast those spells.",
        "Exile target instant or sorcery card from a graveyard. Copy that card three times. You may cast the copies without paying their mana costs.",
        "Exile target instant or sorcery card from a graveyard. Copy that card X times, where X is the number of creatures you control. You may cast the copies without paying their mana costs."
      ]
    Foldable.traverse_
      (rare permanent)
      [ "You may play lands and cast spells from the top of your library." <> life,
        "You may play lands and cast spells from among cards in your graveyard you've surveilled this turn." <> life,
        "Once during each of your turns, you may cast a spell from among cards in your graveyard that were milled this turn.",
        "Once during each of your turns, you may cast an artifact spell from your graveyard. If you cast a spell this way, that artifact enters tapped.",
        "Once during each of your turns, you may cast an artifact spell from your graveyard with mana value less than or equal to the number of quest counters on ~.",
        "Once during each of your turns, you may cast a spell from your hand or the top of your library without paying its mana cost.",
        "Once each turn, you may pay {0} rather than pay the mana cost for a spell you cast with mana value X or less, where X is the number of time counters on ~.",
        "Once each turn, you may play a card from exile with a collection counter on it if it was exiled by an ability you controlled, and you may spend mana as though it were mana of any color to cast it.",
        "You may cast noncreature spells from the top of your library. If you cast a spell this way, you may cast it as though it had flash.",
        "During your turn, you may cast cards exiled with ~ and you may cast them as though they had flash. Mana of any type can be spent to cast those spells.",
        "You may cast spells from among cards in exile your opponents own with ice counters on them, and you may spend mana from snow sources as though it were mana of any color to cast those spells.",
        "You may play lands and cast noncreature spells from among cards you exiled that have fetch counters on them, and you may spend mana as though it were mana of any color to cast those spells.",
        "You may play lands and cast spells from among cards you own in exile with croak counters on them.",
        "You may play cards you don't own with stash counters on them from exile, and mana of any type can be spent to cast those spells.",
        "You may cast ~ from your graveyard, but not from anywhere else.",
        "You may cast ~ from your graveyard or from exile.",
        "{X}, {T}: Copy the exiled card. You may cast the copy without paying its mana cost. X is the mana value of the exiled card.",
        "{2}, Exile ~ from your hand: Target land gains \"{T}: Add {B}, {R}, or {G}\" until ~ is cast from exile. You may cast ~ for as long as it remains exiled.",
        "When ~ dies, you may cast it from your graveyard as an Adventure until the end of your next turn.",
        "Whenever ~ attacks, exile up to one target instant or sorcery card from defending player's graveyard. If you do, copy it. You may cast the copy by paying {3} rather than paying its mana cost.",
        "Whenever ~ attacks, until end of turn, you may look at the top card of your library any time and you may play cards from the top of your library." <> life,
        "Whenever one or more opponents lose life, you may cast target instant or sorcery card from your graveyard. If that spell would be put into your graveyard, exile it instead. Do this only once each turn."
      ]
    -- A number worked out for the offer is a clause of its own, or the offer would
    -- have been carried out with nothing cast.
    let clausesOf text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          mode <- Foldable.toList (Modal.modes m)
          [Foldable.toList (Mode.clauses mode)]
        untaken = fmap (Maybe.mapMaybe Clause.ifTaken) . clausesOf
        none = IfTaken.NoneTaken . NonEmpty.singleton . ClauseIndex.MkClauseIndex
    Spec.assertEqWith s "after a number" (untaken (until_ <> "You may cast that card without paying its mana cost if the spell's mana value is less than the number of Mountains you control. If you don't, put that card into your hand.")) [[none 2]]
    Spec.assertEqWith s "after none" (untaken (until_ <> "You may cast that card without paying its mana cost if that spell's mana value is 8 or less. If you don't, put that card into your hand.")) [[none 1]]
    -- Of the card, not of the half cast (CR 709.4b).
    let offered text = do
          clauses <- clausesOf text
          Effect.OfferCast o <- Foldable.concatMap (Foldable.toList . Clause.effects) clauses
          [(fmap (\r -> case r of ObjectRef.EachCardFromAmong e -> Just (EachCardFromAmong.filter e); _ -> Nothing) (OfferCast.ref o), CastOffer.restriction (OfferCast.offer o))]
    Spec.assertEqWith s "asked of the card" (offered (top <> "You may cast that card without paying its mana cost if its mana value is odd.")) [(Just (Just (Filter.MeasureParity Measure.ManaValue (ParityOperand.Printed Parity.Odd))), Nothing)]
    -- Declined, the offer was not taken, though the spell's exile was arranged.
    Spec.assertEqWith
      s
      "do this"
      ( do
          t <- Maybe.mapMaybe (\a -> case a of Ability.Triggered t -> Just t; _ -> Nothing) (Ability.parse permanent (Text.pack "whenever ~ attacks, you may cast target instant card from your graveyard. if that spell would be put into your graveyard, exile it instead. do this only once each turn."))
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          pure (fmap (Foldable.length . Clause.effects) (Foldable.toList (Mode.clauses mode)))
      )
      [[1, 1]]
    Spec.assertEqWith s "if you don't, of an exile too" (untaken "You may cast target instant card from your graveyard. If that spell would be put into your graveyard, exile it instead. If you don't, draw a card.") []
    -- "Otherwise" is of what is asked of the spell, and nothing is asked here.
    Spec.assertEqWith s "nothing asked" (untaken (until_ <> "You may cast that card without paying its mana cost. Otherwise, put it into your hand.")) []

  -- CR 120.4a, CR 120.10, CR 208.2b, CR 500.8, CR 614.10, CR 702.26b.
  Spec.it s "reads what becomes of phases and turns, what phases out and excess damage" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        barring = "When ~ enters, target creature phases out. It can't phase in for as long as you control ~."
        harmed whom = "~ deals 5 damage to any target. If excess damage was dealt to " <> whom <> " this way, draw a card."
    Foldable.traverse_
      (rare Scope.empty)
      [ "After this main phase, there are two additional combat phases. At the beginning of each combat this turn, untap all creatures that attacked this turn.",
        "Untap all creatures that attacked this turn. If it's a main phase, there is an additional combat phase after this phase, followed by an additional main phase.",
        "~ deals X damage to target creature, where X is the number of instant and sorcery cards in your graveyard. Excess damage is dealt to that creature's controller instead.",
        "~ deals 4 damage to target creature. Excess damage is dealt to that creature's controller instead.",
        "~ deals 5 damage to any target. If excess damage was dealt to a permanent this way, create that many tapped Treasure tokens.",
        "Target creature you control fights target creature an opponent controls. If the creature the opponent controls is dealt excess damage this way, add that much {R}.",
        harmed "a creature"
      ]
    Foldable.traverse_
      (rare permanent)
      [ barring,
        "When ~ enters, each creature target opponent controls phases out. Until the end of your next turn, they can't phase in.",
        "When ~ enters, it and up to one target creature you control phase out.",
        "Whenever ~ blocks or becomes blocked by a creature, ~ and that creature phase out.",
        "When ~ dies, return it to the battlefield under its owner's control at the beginning of the next end step and you skip your next draw step.",
        "As ~ enters, it becomes your choice of a 3/3 creature with flying, a 2/5 creature with vigilance, or a 0/12 creature with defender.",
        "As ~ enters, it becomes your choice of a 3/3 artifact creature or a 1/6 Wall artifact creature with defender in addition to its other types.",
        "If a player would begin an extra turn, that player skips that turn instead.",
        "If an opponent would begin an extra turn, that player skips that turn instead.",
        "If you would begin your turn while ~ is tapped, you may skip that turn instead. If you do, untap ~.",
        "If you would begin your draw step, you may skip that step instead. If you do, you gain 2 life."
      ]
    -- What would begin is what is skipped.
    Spec.assertEqWith s "a step is no turn" (Ability.parse permanent (Text.pack "if you would begin your draw step, you may skip that turn instead. if you do, you gain 2 life.")) []
    let clausesOf scope text = do
          ability <- Ability.parse scope (Text.toLower (Text.pack text))
          modal <- case ability of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          Foldable.toList (Modal.modes modal) >>= Foldable.toList . Mode.clauses
        askedOf c = case c of
          Condition.All cs -> Foldable.length cs
          _ -> 1
    -- "Any target" may be a planeswalker, which "a creature" leaves out.
    Spec.assertEqWith s "a creature, asked" (fmap (fmap askedOf . Clause.condition) (clausesOf Scope.empty (harmed "a creature"))) [Nothing, Just 2]
    Spec.assertEqWith s "a permanent, not" (fmap (fmap askedOf . Clause.condition) (clausesOf Scope.empty (harmed "a permanent"))) [Nothing, Just 1]
    -- What has phased out is out of the prohibition's sight, so that comes first.
    let named e = case e of
          Effect.Prohibit _ -> "prohibited"
          Effect.PhaseOut _ -> "phased out"
          _ -> "other"
    Spec.assertEqWith s "held before it goes" (fmap (fmap named . Foldable.toList . Clause.effects) (clausesOf permanent barring)) [["prohibited", "phased out"]]

  -- CR 607.2, CR 608.2g, CR 611.3d, CR 707.12.
  Spec.it s "reads copies cast, spells asked of later and a land or a spell played" $ do
    let creature = Set.singleton (Filter.HasCardType CardType.Creature)
        permanent = Scope.empty {Scope.permanent = True, Scope.kinds = creature}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        reveal = "Whenever an opponent casts a spell from their hand, reveal the top card of your library. If it shares a card type with that spell, "
        hasted = "Target opponent exiles cards from the top of their library until they exile a creature card. You may cast that card without paying its mana cost. If you cast a creature spell this way, it gains haste."
        copied = "Exile target instant card from your graveyard and copy it. You may cast the copy. If you do, you lose 2 life."
        plain = "You may cast an instant spell from your hand without paying its mana cost. If you cast a spell this way, draw a card."
        banished = "You may cast target instant card from your graveyard. If that spell would be put into your graveyard, exile it instead. If you cast a spell this way, draw a card."
    Foldable.traverse_
      (rare Scope.empty)
      [ "Exile target spell with mana value 4 or less.",
        "Exile the top ten cards of your library. Choose an instant or sorcery card exiled this way and copy it three times. You may cast the copies without paying their mana costs.",
        "Exile three cards at random from your graveyard. Choose a nonland card from among them and copy it. You may cast the copy without paying its mana cost.",
        "Exile target instant card from your graveyard. For each card exiled this way, copy it, and you may cast the copy without paying its mana cost.",
        "Exile target instant card from your graveyard. Creatures you control get +X/+0 until end of turn, where X is that card's mana value. Whenever a creature you control deals combat damage to a player this turn, copy the exiled card. You may cast the copy without paying its mana cost.",
        copied,
        banished,
        plain,
        hasted,
        "Target player reveals their hand. You choose an instant card from it and exile that card. You may cast that card for as long as it remains exiled. At the beginning of the next end step, if you haven't cast the card, return it to its owner's hand.",
        "Search target opponent's library for a card and exile it. Then that player shuffles. Until your next turn, you may play that card. At the beginning of your next upkeep, if you haven't played it, put it into its owner's graveyard.",
        "Exile target nonland permanent. For as long as that card remains exiled, its owner may play it. A spell cast by an opponent this way costs {2} more to cast.",
        "You may cast up to three spells from among face-up cards your opponents own from exile without paying their mana costs.",
        "Return target creature card from your graveyard to the battlefield. If that creature would leave the battlefield, exile it instead of putting it anywhere else.",
        "Return target creature to its owner's hand, then that player exiles a card from their hand."
      ]
    Foldable.traverse_
      (rare permanent)
      [ "Whenever ~ attacks, exile an instant card at random from your graveyard. Then copy each card exiled with ~. You may cast any number of the copies without paying their mana costs.",
        "Whenever ~ attacks, copy each exiled card you own with a kick counter on it. You may cast the copies.",
        "Exile any number of black cards from your graveyard with fifteen or more black mana symbols among their mana costs: Copy those exiled cards. You may cast up to three of the copies without paying their mana costs.",
        "Exile any number of historic cards from your graveyard with total mana value 30 or greater: Draw a card.",
        "{T}: Roll a d20. Activate only as a sorcery.\n1\8212\&9 | Draw a card.\n10\8212\&20 | You gain 2 life.",
        "At the beginning of each player's upkeep, that player exiles a card at random from their hand. The player may play that card this turn. At the beginning of the next end step, if the player hasn't played the card, they put it into their graveyard.",
        reveal <> "that opponent may cast the revealed card without paying its mana cost.",
        "When ~ leaves the battlefield, the exiled card's owner may cast that card without paying its mana cost.",
        "When ~ leaves the battlefield, the exiled card's owner creates an X/X blue Illusion creature token, where X is the mana value of the exiled card.",
        "Once each turn, you may pay {0} rather than pay the mana cost for a spell you cast that you don't own with mana value 3 or less.",
        "Once each turn, you may play a historic land or cast a historic spell from the top of your library. When you do, create a Food token.",
        "Once during each of your turns, you may play a land or cast a permanent spell from among cards in your graveyard that were put there from your library this turn.",
        "During each player's turn, that player may play a land or cast a spell from among cards exiled with ~, and they may spend mana as though it were mana of any color to cast that spell. When they do, exile the top card of their library.",
        "During each player's turn, that player may cast a spell from among the cards they don't own exiled with ~, and mana of any type can be spent to cast it.",
        "You may play lands and cast Ninja spells from the top of your library. If you cast a creature spell this way, that creature enters with an additional +1/+1 counter on it.",
        "You may cast creature spells from the top of your library. If you cast a creature spell this way, it gains haste until end of turn."
      ]
    -- What a quoted ability calls what has it.
    Foldable.for_
      [ (Scope.empty, "this creature", "Until end of turn, target creature gains haste and \"If @ would leave the battlefield, exile it instead of putting it anywhere else.\""),
        (permanent, "this permanent", "Once during each of your turns, you may play a land from your graveyard or cast a permanent spell with mana value 3 or less from your graveyard. If you do, it gains \"When @ is put into a graveyard from the battlefield, exile it and you gain 2 life.\""),
        (permanent, "this permanent", "You may cast Aura and Equipment spells from the top of your library. When you cast an Equipment spell this way, it gains \"When @ enters, attach it to target creature you control.\"")
      ]
      ( \(scope, noun, text) -> do
          let named with = Text.replace (Text.pack "@") (Text.pack with) (Text.pack text)
              read_ = Ability.parse scope (Text.toLower (named Reference.self))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (named noun) . Ability.render (Text.pack Reference.self) scope {Scope.wanted = Just (Text.toLower (named noun))}) read_) (text <> ": worded otherwise")
      )
    let modesOf scope text = do
          ability <- Ability.parse scope (Text.toLower (Text.pack text))
          modal <- case ability of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          Foldable.toList (Modal.modes modal)
        taken = fmap (fmap Clause.ifTaken . Foldable.toList . Mode.clauses) . modesOf Scope.empty
        any_ = Just . IfTaken.AnyTaken . NonEmpty.singleton . ClauseIndex.MkClauseIndex
    -- "If you do" is of the copy cast, the exile being done whether or not it is;
    -- and "if you cast a spell this way" is not of what becomes of the spell.
    Spec.assertEqWith s "if the copy is cast" (taken copied) [[Nothing, Nothing, any_ 1]]
    Spec.assertEqWith s "if a spell is cast so" (taken banished) [[Nothing, Nothing, any_ 0]]
    Spec.assertEqWith s "of a bare offer" (taken plain) [[Nothing, any_ 0]]
    -- Of the spell, whatever the card was.
    Spec.assertEqWith s "if a creature spell is" (fmap (fmap (Maybe.isJust . Clause.condition) . Foldable.toList . Mode.clauses) (modesOf Scope.empty hasted)) [[False, False, True]]
    -- A card revealed is not "that spell".
    let countered text = do
          clause <- modesOf permanent text >>= Foldable.toList . Mode.clauses
          Maybe.mapMaybe (\e -> case e of Effect.Counter c -> Just (Counter.ref c); _ -> Nothing) (Foldable.toList (Clause.effects clause))
    Spec.assertEqWith s "that spell" (countered (reveal <> "counter that spell.")) [ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatSpell"))]
    -- "A creature spell this way" says which only of a rule for creature spells.
    Spec.assertEqWith s "of other spells too" (Ability.parse permanent (Text.pack "you may cast artifact spells from the top of your library. if you cast a creature spell this way, it gains haste until end of turn.")) []

  -- CR 603.1, CR 603.2.
  Spec.it s "reads what a trigger watches for" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        bearing kind host = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType kind), Scope.host = [Text.pack host]}
        befalls = befallsAs "Whenever "
        befallsAs word scope what = let text = word <> what <> ", draw a card." in inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        triggers scope text = Maybe.mapMaybe (\a -> case a of Ability.Triggered t -> Just t; _ -> Nothing) (Ability.parse scope (Text.pack text))
        does scope text = triggers scope text >>= Foldable.toList . Modal.modes . TriggeredAbility.modal >>= Foldable.toList . Mode.clauses >>= Foldable.toList . Clause.effects
        drawn = Maybe.mapMaybe (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing)
    Foldable.traverse_
      (befalls permanent)
      [ "a permanent you control is put into a graveyard",
        "~ becomes tapped to pay a teamwork cost",
        "a permanent you control enters tapped",
        "~ and/or one or more other Vampires you control enter",
        "~ deals combat damage to one or more blocking creatures",
        "a creature you control with power or toughness 1 or less dies",
        "a creature with a charge counter on it dies or is put into exile",
        "a creature with counters on it dies",
        "a creature you control but don't own dies",
        "an opponent activates an ability of an artifact they control",
        "a permanent is returned to your hand",
        "a spell or ability you control counters a spell",
        "you attack a player with one or more creatures with power 4 or greater",
        "an instant or sorcery spell you control deals damage",
        "an instant or sorcery spell you control deals damage to an opponent or battle",
        "an Aura becomes attached to ~",
        "~ deals damage to one or more creatures",
        "~ transforms into ~ or dies",
        "a player activates an ability that isn't a mana ability",
        "a creature other than ~ is exiled from the battlefield",
        "a Detective you control enters or is turned face up",
        "you gain life for the first time during each of your turns",
        "~ enters or becomes tapped",
        "one or more +1/+1 counters are put on one or more Humans you control",
        "a permanent you control transforms or a permanent you control enters transformed",
        "a creature you control deals damage to a creature or player",
        "a permanent you control transforms into a non-Human creature",
        "one or more lands enter under an opponent's control without being played",
        "one or more nontoken Merfolk you control become tapped",
        "~ deals 6 or more damage to an opponent",
        "~ deals damage to a Dinosaur",
        "one or more other creatures you control leave the battlefield without dying",
        "you cast an instant spell during your main phase",
        "a source you control deals 5 or more damage to a player",
        "one or more cards are put into a library from anywhere",
        "~ deals damage to a Goblin or Orc",
        "a player loses the game",
        "you activate an ability that targets a creature or player",
        "you activate an ability with {X} in its activation cost that isn't a mana ability",
        "a Sliver deals damage",
        "a creature you control mutates",
        "an opponent attacks you with two or more creatures",
        "one or more players sacrifice one or more creatures",
        "one or more of your opponents are dealt combat damage during your turn",
        "~ deals damage to a creature or opponent",
        "a creature you control fights",
        "you tap a permanent for {C}",
        "one or more Pirates you control deal damage to a player",
        "one or more creatures attack one of your opponents",
        "you activate a boast ability",
        "you attack with ~ and/or your commander",
        "one or more creatures attack you and aren't blocked",
        "a creature you control attacks or enters attacking",
        "~ attacks or blocks while you control a Dinosaur",
        "~ and at least one Human attack",
        "~ enlists a creature",
        "you activate ~'s outlast ability",
        "one or more creatures you control become blocked",
        "an opponent plays a nonbasic land",
        "the final chapter ability of a Saga you control triggers",
        "one or more players discard one or more cards",
        "~ is dealt 3 or more damage",
        "you put one or more +1/+1 counters on one or more other Heroes you control",
        "~ or a commander you control attacks alone",
        "a creature you control attacks a player alone",
        "a player attacks one or more of your opponents",
        "another nonland permanent you control is returned to its owner's hand",
        "you copy an instant spell",
        "an opponent attacks another one of your opponents",
        "~ or another Spirit you control phases in",
        "you draw your first or second card each turn",
        "one or more cards are put into exile from your library and/or your graveyard",
        "~ blocks two or more creatures",
        "you cast your first spell with {X} in its mana cost each turn",
        "a nontoken permanent is put into a player's graveyard from the battlefield",
        "an opponent attacks you",
        "one or more creatures your opponents control are dealt excess noncombat damage",
        "one or more opponents are dealt noncombat damage",
        "you attack with ~ and another legendary creature",
        "a creature with deathtouch blocks or becomes blocked by ~",
        "a source you control deals noncombat damage to one or more of your opponents during your turn",
        "a spell you've cast is countered",
        "a creature you control enters with a counter on it",
        "a source you control deals damage to another player",
        "one or more opponents each lose exactly 1 life",
        "an Archer you control deals damage to a creature",
        "an opponent is dealt 3 or more damage by a single source",
        "~ and at least one other Warrior attack",
        "an opponent commits a crime",
        "a permanent is put into an opponent's graveyard",
        "an artifact an opponent controls becomes tapped or an opponent activates an artifact's ability without {T} in its activation cost",
        "a +1/+1 counter is removed from ~",
        "a player plays a card exiled with ~",
        "a spell or ability causes a player to shuffle their library",
        "a spell or ability causes its controller to shuffle their library",
        "one or more goaded creatures deal combat damage to one of your opponents",
        "you cast a spell with {H} in its mana cost",
        "one or more cards are put into exile from your graveyard",
        "another creature you control with base power 1 enters",
        "~ becomes renowned",
        "the fourth plan counter is put on ~",
        "a spell or ability an opponent controls causes a land to be put into your graveyard from the battlefield",
        "a player kicks a spell",
        "you activate a ninjutsu ability",
        "one or more artifacts and/or creatures you control are put into a graveyard from the battlefield",
        "damage that would be dealt to you is prevented",
        "you cast your first instant or sorcery spell from your graveyard each turn",
        "you play a land or cast a spell from anywhere other than your hand",
        "an Aura you control becomes attached to a creature you control",
        "a creature you control exploits a nontoken creature",
        "another artifact you control enters or leaves the battlefield",
        "~ is dealt noncombat damage",
        "one or more cards are put into exile during your turn",
        "~ or another creature is returned to your hand from the battlefield",
        "~ becomes saddled for the first time each turn",
        "you clash and win",
        "a source you control other than ~ deals damage to an opponent",
        "a noncreature source you control deals damage",
        "one or more noncreature permanents are returned to hand",
        "a red source you control deals damage to one or more permanents and/or players",
        "~ attacks a battle",
        "~ attacks the player with the most life or tied for most life",
        "~ attacks the monarch",
        "your commander attacks",
        "you cast your third spell in a turn",
        "you cast a spell using teamwork",
        "a permanent is returned to a player's hand",
        "you draw your first card during each of your draw steps",
        "one or more creatures deal combat damage to you",
        "an opponent gains control of a permanent from you",
        "you play a card exiled with ~",
        "another creature you control enters while ~ has a -1/-1 counter on it",
        "~ becomes tapped while it has a -1/-1 counter on it",
        "you cast a spell while ~ is attacking",
        "you tap a land for mana while you're the monarch",
        "another nontoken creature dies while you're the monarch",
        "a creature you control dies while ~ is in your graveyard"
      ]
    Foldable.traverse_
      (befalls (bearing CardType.Artifact "equipped creature"))
      [ "equipped creature blocks or becomes blocked by a creature",
        "equipped creature becomes blocked by one or more colorless creatures",
        "equipped creature deals damage to a blocking creature",
        "equipped creature transforms",
        "equipped creature attacks the player with the most life or tied for most life",
        "equipped creature blocks a creature",
        "equipped creature blocks or becomes blocked by a Vampire"
      ]
    -- CR 603.8.
    Foldable.traverse_
      (befallsAs "When " permanent)
      [ "an opponent has 10 or less life",
        "a player has no cards in hand",
        "an opponent controls a creature with power 4 or greater",
        "~'s power is 7 or greater"
      ]
    Foldable.traverse_
      (befalls (bearing CardType.Enchantment "enchanted creature"))
      [ "enchanted creature deals damage to you",
        "enchanted creature is turned face up",
        "enchanted opponent draws a card"
      ]
    let harness = "Whenever equipped creature blocks or becomes blocked by a creature, the other creature gains first strike until end of turn."
    inWording (bearing CardType.Artifact "equipped creature") {Scope.wanted = Just (Text.toLower (Text.pack harness))} harness
    -- "While" is of the event alone, so is not asked again (CR 603.4).
    Spec.assertEqWith s "while" (fmap TriggeredAbility.checked (triggers permanent "whenever a creature you control dies while you're the monarch, draw a card.")) [InterveningCheck.OnTriggerOnly]
    Spec.assertEqWith s "in the graveyard" (fmap TriggeredAbility.functionsFrom (triggers permanent "whenever a creature you control dies while ~ is in your graveyard, draw a card.")) [Set.singleton Zone.Graveyard]
    -- The cards the event moved, which it counts.
    Spec.assertEqWith s "that many" (drawn (does permanent "whenever one or more cards are put into exile from your graveyard, draw that many cards.")) [Quantity.InSlot Target.thatMuchSlot]
    -- As it last existed, since the card has no counters (CR 603.10a).
    Spec.assertEqWith s "its counters" (drawn (does permanent "whenever a creature with counters on it dies, draw a card for each counter on it.")) [Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Oracle.Trigger.departedPermanent Quantity.ObjectCountersOfAnyKind)]
    -- Other than the one dealt damage.
    Spec.assertBool
      s
      ( Foldable.any
          (\e -> case e of Effect.DealDamage d -> Foldable.any (Foldable.elem (Filter.Not (Filter.IsBound Target.becameSlot))) (Maybe.mapMaybe (\p -> case DamagePart.ref p of ObjectRef.EachMatching (Filter.And fs) -> Just fs; _ -> Nothing) (Foldable.toList (DealDamage.parts d))); _ -> False)
          (does (bearing CardType.Artifact "equipped creature") "whenever equipped creature deals damage to a blocking creature, ~ deals that much damage to each other creature defending player controls.")
      )
      "each other creature"

  Spec.it s "reads halves, differences and what is done for each player, color or type" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
    Foldable.traverse_
      (rare Scope.empty)
      [ "Discard any number of cards, then draw that many cards plus one.",
        "Each player discards all the cards in their hand, then draws that many cards minus one.",
        "If you have fewer than seven cards in hand, draw cards equal to the difference.",
        "If target opponent has more cards in hand than you, draw cards equal to the difference.",
        "Target opponent loses life equal to the difference between target creature's power and its toughness.",
        "Target opponent loses life equal to the difference between target creature's power and toughness.",
        "Draw half X cards, rounded down.",
        "You gain half X life, rounded down.",
        "You get half X rad counters, rounded up.",
        "Create half X Food tokens, rounded up.",
        "~ deals half X damage, rounded down, to any target, and half X damage, rounded up, to you.",
        "Any number of target players each mill half their library, rounded down.",
        "Target opponent discards half the cards in their hand, rounded down.",
        "Each opponent sacrifices half the creatures they control of their choice, rounded up.",
        "Sacrifice half the lands you control, rounded down.",
        "Look at the top X plus one cards of your library. Put one of them into your hand and the rest into your graveyard.",
        "Create a Treasure token for each creature you controlled that dealt combat damage to a player this turn.",
        "Create a Treasure token for each nontoken creature you controlled that died this turn.",
        "Draw a card for each card in your hand with mana value 4 or greater.",
        "Draw a card for each spell you've cast this turn other than the first.",
        "Draw a card for each creature target player controls, then draw a card for each creature another target player controls.",
        "Draw a card for each counter among creatures target player controls.",
        "~ deals damage to each player equal to twice the number of creatures that player controls with flying.",
        "You gain life equal to the number of cards with a cycling ability in your graveyard.",
        "You gain life equal to the greatest number of creatures you control that have a creature type in common.",
        "You gain life equal to the greatest number of creatures a player controls.",
        "You gain life equal to the greatest number of artifacts an opponent controls.",
        "You gain life equal to the greatest number of cards an opponent has drawn this turn.",
        "Destroy all nonblack creatures. ~ deals X plus 3 damage to you, where X is the number of creatures that died this way.",
        "Destroy all creatures target player controls. For each creature that died this way, that player creates two 1/1 red Goblin creature tokens.",
        "Destroy all creatures. If a creature died this way, draw a card.",
        "Choose target artifact creature you control. For each creature chosen this way, create a token that's a copy of it.",
        "Choose each artifact creature you control. For each creature chosen this way, create a token that's a copy of it.",
        "For each color, return up to one target creature card of that color from your graveyard to your hand.",
        "For each permanent type, return up to one card of that type from your graveyard to the battlefield. You lose 3 life for each card returned this way.",
        "Reveal the top ten cards of your library. For each card type, you may put a card of that type from among the revealed cards into your hand. Put the rest on the bottom of your library in a random order.",
        "Reveal the top five cards of your library. For each card type among noncreature spells you've cast this turn, you may put a card of that type from among the revealed cards into your hand. Put the rest on the bottom of your library in a random order.",
        "For each player, choose friend or foe. Each friend discards all cards from their hand, then draws that many cards plus one. ~ deals damage to each foe equal to the number of cards in their hand.",
        "For each player, choose friend or foe. Each friend returns a creature card from their graveyard to their hand. Each foe sacrifices a creature of their choice.",
        "For each player, choose a creature or planeswalker card in that player's graveyard. Put those cards onto the battlefield under your control.",
        "For each player, choose a creature that player controls. Each player sacrifices all creatures they control not chosen this way.",
        "For each player, choose a creature with power 2 or less that player controls. Then destroy all creatures except creatures chosen this way.",
        "For each player, you choose from among the permanents that player controls an artifact, a creature, an enchantment, and a planeswalker. Then each player sacrifices all other nonland permanents they control.",
        "For each player, you choose a creature that player controls. Then each player sacrifices all other creatures they control that don't share a creature type with the chosen creature they control."
      ]
    Foldable.traverse_
      (rare permanent)
      [ "When ~ enters, put a number of +1/+1 counters equal to ~'s power on up to one other target creature.",
        "At the beginning of your upkeep, if you have fewer than seven cards in hand, draw cards equal to the difference.",
        "{1}, Remove X ki counters from ~: For each counter removed, ~ gets +2/+0 until end of turn.",
        "{B}{B}, Pay half your life, rounded up: Destroy target nonblack creature."
      ]

  Spec.it s "reads two events of one subject, and what few triggers watch for" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.choices = Set.singleton Scope.CardName}
        bearing kind host = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType kind), Scope.host = [Text.pack host]}
        equipped = bearing CardType.Artifact "equipped creature"
        enchanted = bearing CardType.Enchantment "enchanted creature"
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        befalls word scope what = wanting scope (word <> what <> ", draw a card.")
        unread text = Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse permanent (Text.pack text))) 0
    Foldable.traverse_
      (befalls "Whenever " permanent)
      [ -- The subject said once.
        "an opponent discards a card or mills one or more cards",
        "~ deals combat damage to a player or dies",
        "an opponent casts a spell with the chosen name or activates an ability of a source with the chosen name",
        "you cast a spell from your graveyard or activate an ability of a card in your graveyard",
        "you cast a spell from exile or a land you control enters from exile",
        -- Unlike events or subjects.
        "~ or another nontoken Spirit you control dies or deals combat damage to a player",
        "one or more creatures you control fight or become blocked",
        "a creature you control or a creature spell you control becomes the target of a spell or ability an opponent controls",
        "a red creature or spell deals damage",
        "a player or permanent becomes the target of an ability you control",
        -- While something holds.
        "~ saddles a Mount or crews a Vehicle during your main phase",
        "an opponent attacks you while you're the monarch",
        "you attack the player who has the initiative",
        "you remove a time counter from ~ while it's exiled",
        -- From somewhere.
        "a creature enters from your graveyard",
        "~ or another permanent enters from a graveyard",
        -- Several creatures as one.
        "~ and another creature attack different players",
        "~ and at least two Zombies attack",
        "you attack with exactly two creatures",
        "all non-Wall creatures you control attack",
        -- An ability triggering for a reason.
        "a creature entering under an opponent's control causes a triggered ability of that creature to trigger",
        "a permanent entering causes a triggered ability to trigger",
        "a creature you control attacking causes a triggered ability of that creature to trigger",
        "a creature has four or more charge counters on it",
        "the fourth spell of a turn is cast",
        "the first noncreature spell of a turn is cast",
        "~ deals combat damage to a player who controls more lands than you",
        "~ deals combat damage to defending player"
      ]
    Foldable.traverse_
      (befalls "When " permanent)
      [ "~ enters from your hand",
        "~ enters from your hand, if it's attacking",
        "~ is exiled from the battlefield while you're activating a craft ability",
        "you sacrifice ~ while casting a spell with emerge",
        "~ has flying",
        "the creature put onto the battlefield with ~ leaves the battlefield",
        "the creature put onto the battlefield with ~ dies",
        "a creature put onto the battlefield with ~ dies"
      ]
    befalls "Whenever " equipped "equipped creature and at least one other creature attack"
    befalls "When " enchanted "enchanted creature becomes tapped or is dealt damage"
    -- What the words after may call what it befell.
    Foldable.traverse_
      (uncurry wanting)
      [ (enchanted, "When enchanted creature becomes tapped or is dealt damage, destroy it."),
        (permanent, "Whenever an artifact becomes tapped or a player activates an artifact's ability without {T} in its activation cost, ~ deals 1 damage to that artifact's controller."),
        (equipped, "Whenever equipped creature blocks or becomes blocked by a creature, destroy both creatures."),
        (permanent, "Whenever an Archer you control deals damage to a creature, that Archer deals that much damage to that creature's controller."),
        (permanent, "Whenever a creature you control deals damage to a creature, destroy the other creature. It can't be regenerated."),
        (permanent, "Whenever a red creature or spell deals damage, ~ deals that much damage to that creature's or spell's controller."),
        (permanent, "Whenever another source you control deals exactly 1 damage to a permanent or player, ~ deals 2 damage to that permanent or player."),
        (permanent, "Whenever one or more creatures deal combat damage to you while you're the monarch, tap those creatures and put a stun counter on each of them."),
        (permanent, "Whenever ~ saddles a Mount or crews a Vehicle during your main phase, that Mount or Vehicle gains flying until end of turn."),
        (permanent, "Whenever a permanent entering causes a triggered ability to trigger, counter that ability unless its controller pays {2}."),
        (permanent, "Whenever a spell or ability an opponent controls destroys a noncreature permanent you control, you may destroy target permanent that opponent controls."),
        (permanent, "Whenever an opponent sacrifices a nontoken permanent or discards a permanent card, you may put that card from a graveyard onto the battlefield under your control."),
        (permanent, "Whenever you attack with exactly two creatures, those creatures gain first strike until end of turn, then draw a card. Whenever either of those creatures deals combat damage to a player this combat, put a +1/+1 counter on it."),
        (Scope.empty, "~ deals 3 damage to target creature. Whenever a creature dealt damage this way dies this turn, draw a card."),
        (Scope.empty, "Prevent all damage that would be dealt to you this turn by a source of your choice. Whenever damage from a black or red source is prevented this way this turn, you gain that much life."),
        (Scope.empty, "The next time a source of your choice would deal damage to you this turn, prevent that damage. When damage is prevented this way, ~ deals that much damage to that source's controller and you draw that many cards."),
        (Scope.empty, "Create a token that's a copy of target creature. The token enters tapped and attacking.")
      ]
    -- Cycled, the source is not on the battlefield: the words say it of the other
    -- card alone.
    unread "whenever you cycle ~ or cycle another card while ~ is tapped, draw a card."
    let asked = do
          Ability.Triggered t <- Ability.parse permanent (Text.pack "whenever you cycle ~ or cycle another card while ~ is on the battlefield, draw a card.")
          [TriggeredAbility.intervening t]
    Spec.assertEqWith s "asked of neither" asked [Nothing]

  Spec.it s "reads more of what triggers wait for, and what is done this way" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature), Scope.choices = Set.singleton Scope.Color, Scope.cited = [Text.pack "Labyrinth of Skophos,"]}
        bearing kind host = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType kind), Scope.host = [Text.pack host]}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        befalls word scope what = wanting scope (word <> what <> ", draw a card.")
        unread text = Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse permanent (Text.pack text))) 0
    Foldable.traverse_
      (befalls "Whenever " permanent)
      [ -- Spells of two kinds, and those after a turn's first.
        "you cast a Faerie or Wizard permanent spell",
        "you cast a Beast or Bird creature spell",
        "you cast a Pegasus, Unicorn, or Horse creature spell",
        "you cast an Adventure instant or sorcery spell",
        "you cast a Phyrexian creature or artifact creature spell",
        "you cast a Doctor spell or creature spell with doctor's companion",
        "you cast an Equipment spell or a spell that targets a creature you control",
        "you cast a spell other than your first spell each turn",
        "an opponent casts an instant spell other than the first instant spell that player casts each turn",
        "another player casts a spell from anywhere other than their hand",
        "you create one or more tokens for the first time each turn",
        -- What leaves, and from where.
        "a permanent owned by another player is put into a graveyard from the battlefield",
        "a noncreature artifact is sacrificed or destroyed",
        "a creature dies or a creature card is put into a graveyard from a library",
        "a creature card leaves an opponent's graveyard",
        "~ or a legendary creature you control enters",
        "a nonblack card is put into a player's graveyard from anywhere",
        -- Being targeted.
        "~ becomes the target of an ability that targets only it",
        "another creature becomes the target of an ability of a land you control named Labyrinth of Skophos",
        "a creature you control becomes the target of a backup ability",
        "you and/or at least one permanent you control becomes the target of a spell or ability an opponent controls",
        -- Counters.
        "one or more loyalty counters are put on planeswalkers you control",
        "one or more time counters are removed from ~",
        "you put one or more counters on a permanent or player",
        -- Damage.
        "~ or an enchanted creature you control deals combat damage to a player",
        "a spell deals damage to ~",
        "a creature deals combat damage to its owner",
        "a source an opponent controls deals damage to you or a permanent you control",
        "a creature of the chosen color deals damage to you or a white creature you control",
        "an instant or sorcery spell you control that targets only a single creature deals damage to that creature",
        "~ or an instant or sorcery spell you control deals damage to a player",
        "an opponent is dealt damage by a red instant or sorcery spell you control or by a red planeswalker you control",
        "one or more creatures you control each with power greater than its base power deals combat damage to a player",
        "your opponents are dealt combat damage, if any of that damage was dealt by a Warrior",
        "~ or a creature it's paired with is dealt damage",
        "combat damage is dealt to you",
        "combat damage is dealt to you or a planeswalker you control",
        -- Attacks.
        "a creature attacks one of your opponents or a planeswalker an opponent controls",
        "~ attacks while you have the most life or are tied for most life",
        "an opponent attacks you and/or one or more planeswalkers you control",
        "an opponent attacks a planeswalker you control with one or more creatures",
        "one or more creatures attack one of your opponents or a planeswalker they control",
        "you attack a player or planeswalker with one or more creatures with power 1 or less",
        "a creature attacking one of your opponents becomes blocked by two or more creatures"
      ]
    Foldable.traverse_
      (befalls "When " permanent)
      [ "you cast ~ from anywhere other than exile",
        "~ is put into your hand from your graveyard",
        "~ is put into exile from the battlefield",
        "~ dies or is put into exile while its power is 4 or greater",
        "the twelfth hour counter is put on ~",
        "you remove the last intervention counter from ~",
        "the last ore counter is removed from ~"
      ]
    wanting permanent "At the beginning of each other player's draw step, that player draws a card."
    Foldable.traverse_
      (befalls "At the beginning of " (bearing CardType.Enchantment "enchanted player"))
      ["enchanted player's first upkeep each turn", "each of enchanted player's postcombat main phases"]
    befalls "Whenever " (bearing CardType.Enchantment "enchanted planeswalker") "you activate a loyalty ability of enchanted planeswalker"
    befalls "Whenever " (bearing CardType.Enchantment "enchanted creature") "enchanted creature or another modified creature you control dies"
    -- What the words after may call what it befell.
    Foldable.traverse_
      (uncurry wanting)
      [ (bearing CardType.Artifact "equipped creature", "Whenever equipped creature mentors a creature, put a shield counter on that creature."),
        (bearing CardType.Enchantment "enchanted planeswalker", "Whenever a creature deals damage to enchanted planeswalker, destroy that creature."),
        (permanent, "Whenever another creature becomes the target of an ability of a land you control named Labyrinth of Skophos, you may have ~ fight that creature."),
        (permanent, "Whenever a creature you control becomes the target of a backup ability, copy that ability. You may choose new targets for the copy."),
        (permanent, "Whenever one or more loyalty counters are put on planeswalkers you control, put that many +1/+1 counters on ~."),
        (permanent, "Whenever a source an opponent controls deals damage to you or a permanent you control, that source's controller loses 2 life unless they pay {1}."),
        (permanent, "Whenever a source an opponent controls deals damage to ~, that source's controller loses that much life unless they sacrifice that many permanents of their choice."),
        (permanent, "Whenever ~ deals combat damage to a creature, that creature's controller loses 2 life unless they pay {2}."),
        (permanent, "When ~ enters, return it to its owner's hand. If you do, you may draw a card."),
        (permanent, "Whenever an opponent attacks a planeswalker you control with one or more creatures, ~ deals 2 damage to that player."),
        (permanent, "Whenever a nonblack card is put into a player's graveyard from anywhere, that player loses 1 life."),
        -- CR 603.12.
        (permanent, "{1}: Draw a card, then discard a card. When you discard a creature card this way, target creature you control can't be blocked this turn."),
        (permanent, "{1}: Draw two cards, then discard two cards. When you discard one or more nonland cards this way, put a +1/+1 counter on ~."),
        (Scope.empty, "Draw a card, then you may discard a card. When you discard a nonland card this way, ~ deals damage equal to that card's mana value to target creature."),
        (Scope.empty, "Exile target card from a graveyard. When a creature card is exiled this way, put a +1/+1 counter on target creature you control."),
        (permanent, "{1}: Exile the top card of your library. You may play that card this turn. When you exile a nonland card this way, ~ deals damage equal to the exiled card's mana value to any target."),
        (permanent, "{1}: Exile the top card of your library. You may play that card this turn. When you play a card this way, ~ deals 2 damage to each player."),
        (permanent, "Whenever ~ attacks, sacrifice any number of artifacts. When you sacrifice one or more artifacts this way, draw that many cards."),
        (permanent, "When ~ enters, it connives. When it connives this way, return up to one target nonland permanent to its owner's hand.")
      ]
    -- Nothing here was discarded, no creature of the source's own mentors, and
    -- none fights itself.
    unread "{1}: Draw a card. When you discard a card this way, draw a card."
    unread "Whenever ~ mentors a creature, draw a card."
    Spec.assertEq s (Foldable.length (Ability.parse Scope.empty (Text.pack "choose target creature an opponent controls. when that creature dies this turn, you gain 3 life. target creature you control fights that creature."))) 0

  Spec.it s "reads the last events triggers wait for, and what else is done this way" $ do
    let creature = Filter.HasCardType CardType.Creature
        having kinds choices = Scope.empty {Scope.permanent = True, Scope.kinds = Set.fromList kinds, Scope.choices = Set.fromList choices}
        permanent = having [creature] []
        chosen = having [creature] [Scope.Color, Scope.Parity]
        cursed = (having [Filter.HasCardType CardType.Enchantment, Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)] []) {Scope.host = [Text.pack "enchanted player"]}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        read_ scope text = Ability.parse scope (Text.pack text)
        unread why scope text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (read_ scope text)) 0
    Foldable.traverse_
      (uncurry wanting)
      [ (permanent, "Whenever an opponent attacks, draw a card."),
        (permanent, "Whenever an opponent attacks with creatures, if two or more of those creatures are attacking you and/or planeswalkers you control, that opponent loses 3 life."),
        (permanent, "Whenever an opponent loses life for the first time during each of their turns, draw a card."),
        (permanent, "Whenever a creature you control is devoured, you gain life equal to the devoured creature's power."),
        (permanent, "Whenever one or more Devils you control attack one or more players, draw a card."),
        (permanent, "Whenever one or more cards are put into exile from your hand or a spell or ability you control exiles one or more permanents from the battlefield, put that many +1/+1 counters on ~."),
        (permanent, "Whenever a spell or ability you control causes one or more cards to be exiled from an opponent's library, draw a card."),
        (Scope.empty, "Whenever a spell or ability an opponent controls causes you to discard cards this turn, return those cards from your graveyard to your hand."),
        (permanent, "Whenever an opponent casts a creature or planeswalker spell with the same name as a card in their graveyard, that player loses 10 life."),
        (cursed, "Whenever enchanted player casts a spell other than the first spell they cast each turn or copies a spell, ~ deals 2 damage to them."),
        (having [Filter.HasCardType CardType.Conspiracy] [], "At the beginning of the first upkeep, draw a card."),
        -- Descriptions.
        (permanent, "{T}: Target 1/1 creature gets +1/+2 until end of turn."),
        (chosen, "Whenever an opponent casts a spell with mana value of the chosen quality, draw a card."),
        (chosen, "Each creature without mana value of the chosen quality enters tapped."),
        (Scope.empty, "Choose odd or even. Return each creature with power of the chosen quality to its owner's hand."),
        (permanent, "Whenever you cast a permanent spell using mana produced by ~, target permanent you control becomes a copy of that spell until end of turn."),
        (permanent, "Whenever a creature or planeswalker an opponent controls with a bounty counter on it is dealt damage, destroy it."),
        -- What follows an event.
        (chosen, "Whenever a basic land is tapped for mana of the chosen color, its controller adds an additional one mana of that color."),
        (permanent, "Whenever you cast an instant or sorcery spell that targets only ~, copy that spell for each other creature you control that the spell could target. Each copy targets a different one of those creatures."),
        (permanent, "Whenever ~ attacks, ~ deals 2 damage to target opponent, creature an opponent controls, or planeswalker an opponent controls."),
        (permanent, "Whenever ~ attacks, you may create a token that's a copy of a nonlegendary enchantment you control."),
        (permanent, "When ~ dies, exile it with three time counters on it and it gains suspend."),
        (permanent, "Whenever ~ attacks, return up to one target spell to its owner's hand."),
        (permanent, "When you remove the last intervention counter from ~, the game is a draw."),
        -- CR 603.12.
        (Scope.empty, "Reveal cards from the top of your library until you reveal a nonland card. Put the revealed cards on the bottom of your library in a random order. When you reveal a nonland card this way, ~ deals damage equal to that card's mana value to any target."),
        (Scope.empty, "Reveal the top two cards of your library and put them into your hand. When you reveal one or more nonland cards this way, ~ deals damage equal to their total mana value to any target."),
        (permanent, "Whenever ~ attacks, you may discard any number of land cards. When you discard one or more cards this way, ~ deals twice that much damage to target creature."),
        (permanent, "Whenever ~ attacks, look at the top six cards of your library. You may put any number of Equipment cards from among them onto the battlefield. Put the rest on the bottom of your library in a random order. When you put one or more Equipment onto the battlefield this way, you may attach one of them to a Samurai you control."),
        (Scope.empty, "Look at the top seven cards of your library. You may put a creature card from among them onto the battlefield. Put the rest on the bottom of your library in a random order. When a creature is put onto the battlefield this way, it deals damage equal to its power to target creature an opponent controls."),
        (Scope.empty, "Search your library for a basic land card, put it onto the battlefield tapped, then shuffle. When you search your library this way, put a +1/+1 counter on target creature you control."),
        (Scope.empty, "~ deals 7 damage to target creature. When it deals excess damage this way, destroy target artifact with mana value less than or equal to that amount of excess damage."),
        (Scope.empty, "Target creature you control fights target creature an opponent controls. When excess damage is dealt to the creature an opponent controls this way, draw a card."),
        (permanent, "{1}: Regenerate ~. When it regenerates this way, put a -1/-1 counter on it.")
      ]
    -- CR 608.2h: whoever controlled the land, which the Aura is on no longer.
    unread "that land is gone" ((having [Filter.HasCardType CardType.Enchantment] []) {Scope.host = [Text.pack "enchanted land"]}) "when the last ore counter is removed from ~, destroy enchanted land and ~ deals 3 damage to that land's controller."
    -- CR 400.7: the event is of what is exiled, never of the source leaving.
    let exiled = do
          Ability.Triggered t <- read_ permanent "whenever one or more cards are put into exile from your hand or a spell or ability you control exiles one or more permanents from the battlefield, draw a card."
          TriggerCondition.AnyOf cs <- [TriggeredAbility.condition t]
          TriggerCondition.CausedBy c <- cs
          TriggerCondition.Leaves l <- [CausedBy.condition c]
          [LeavesTrigger.permanent l]
    Spec.assertEqWith s "whatever permanent it is" exiled [LeavingPermanent.Matching (Filter.And [])]
    unread "nothing was revealed" permanent "{1}: draw a card. when you reveal a creature card this way, draw a card."
    unread "nothing was put there" permanent "{1}: draw a card. when a creature is put onto the battlefield this way, draw a card."
    unread "no library was searched" permanent "{1}: draw a card. when you search your library this way, draw a card."
    unread "no damage was dealt" permanent "{1}: draw a card. when excess damage is dealt to the creature an opponent controls this way, draw a card."
    unread "no quality was chosen" permanent "each creature with mana value of the chosen quality has haste."
    unread "it is not there as the game begins" permanent "at the beginning of the first upkeep, draw a card."

  Spec.it s "reads \"that many\" of what an instruction did or said, and the greatest of what a player controls" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        effectsOf scope text = do
          a <- Ability.parse scope (Text.pack text)
          m <- case a of
            Ability.Spell x -> [x]
            Ability.Triggered x -> [TriggeredAbility.modal x]
            _ -> []
          pure (foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m))
        drawn = Maybe.mapMaybe (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing)
        bound = Maybe.mapMaybe (\e -> case e of Effect.BindAmount _ -> Just (); _ -> Nothing)
        unread why text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (Ability.parse Scope.empty (Text.pack text))) 0
    Foldable.traverse_
      (uncurry wanting)
      [ (Scope.empty, "Exile all artifacts target player controls, then draw that many cards."),
        (Scope.empty, "Return up to two target creature cards from your graveyard to the battlefield. Create that many Treasure tokens."),
        (Scope.empty, "Exile all the cards from your hand, then draw that many cards."),
        (Scope.empty, "Remove all +1/+1 counters from target creature you control. You gain that much life."),
        (Scope.empty, "Target opponent loses 1 life for each artifact you control. You gain that much life."),
        (Scope.empty, "Draw cards equal to the number of artifacts you control, then discard that many cards."),
        (Scope.empty, "You gain life equal to the number of lands you control. If ~ was kicked, you gain twice that much life instead."),
        (Scope.empty, "If you control an artifact, you gain life equal to the number of lands you control. Otherwise, you lose that much life."),
        (Scope.empty, "Target opponent exiles an artifact they control."),
        (Scope.empty, "Each opponent exiles a creature they control."),
        (Scope.empty, "Target player sacrifices a creature they control with the greatest toughness among creatures they control."),
        (Scope.empty, "Each opponent sacrifices an artifact they control with the greatest mana value."),
        (Scope.empty, "Target opponent exiles a creature they control with the greatest power."),
        (Scope.empty, "Search your library for an artifact card with mana value X or less, where X is the number of lands you control, put that card onto the battlefield, then shuffle."),
        (Scope.empty, "Counter target spell unless its controller pays mana equal to the number of artifacts you control."),
        (Scope.empty, "Exile all opponents' graveyards."),
        (Scope.empty, "Reveal cards from the top of your library until you reveal a creature card. Put that card onto the battlefield, then shuffle the rest into your library."),
        (permanent, "Creatures with toughness greater than the number of lands you control can't attack."),
        (permanent, "Whenever ~ attacks, exile cards equal to its power from the top of your library."),
        (permanent, "Whenever you sacrifice an artifact, you gain life equal to its mana value.")
      ]
    -- CR 111.7, CR 713.8e: of permanents as they were, tokens and all, not of the
    -- cards there are since.
    let exiled = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.BeforeMove (SlotName.MkSlotName (Text.pack "exiled")), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
    Spec.assertEqWith s "as many as were exiled" (fmap drawn (effectsOf Scope.empty "exile all artifacts, then draw that many cards.")) [[exiled]]
    -- An event's own number is so called whatever is exiled after it.
    Spec.assertEqWith s "as much as the event" (fmap drawn (effectsOf permanent "whenever you gain life, exile all artifacts, then draw that many cards.")) [[Quantity.InSlot Target.thatMuchSlot]]
    -- CR 608.2h: counted once, before a card drawn is one more.
    Spec.assertEqWith s "counted once" (fmap (\es -> (Foldable.length (bound es), drawn es)) (effectsOf Scope.empty "draw cards equal to the number of cards in your hand, then discard that many cards.")) [(1, [Quantity.InSlot SharedAmount.counted])]
    unread "one is no many" "draw a card. discard that many cards."
    unread "no number was said" "tap target creature. draw that many cards."
    unread "no number was said to double" "tap target creature. if you control an artifact, ~ deals twice that much damage to target player instead."
    unread "measured among others" "target player sacrifices a creature they control with the greatest power among artifacts they control."
    unread "nothing was revealed" "draw a card, then shuffle the rest into your library."

  Spec.it s "reads halves rounded in a sentence of their own, and other numbers and descriptions few cards have" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        read_ text = Ability.parse Scope.empty (Text.toLower (Text.pack text))
        unread why text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (read_ text)) 0
        effectsOf text = do
          Ability.Spell m <- read_ text
          foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m)
        roundings es = do
          e <- es
          q <- case e of
            Effect.Draw d -> [Draw.quantity d]
            Effect.LoseLife l -> [LifeLoss.quantity l]
            _ -> []
          case q of
            Quantity.Arithmetic (Arithmetic.Quotient x) -> [Quotient.rounding x]
            _ -> []
    Foldable.traverse_
      (uncurry inWording)
      [ (Scope.empty, "Target player loses half their life, then discards half the cards in their hand. Round up each time."),
        (Scope.empty, "You gain half X life and draw half X cards. Round down each time."),
        (Scope.empty, "Draw cards equal to the total number of cards you own in exile and in your graveyard that have an Adventure."),
        (Scope.empty, "Each opponent creates X minus one 1/1 white Soldier creature tokens."),
        (Scope.empty, "For each player, choose an artifact card in that player's graveyard. Put those cards onto the battlefield under your control. They're red Goblins in addition to their other colors and types and they gain haste."),
        (permanent, "At the beginning of each player's upkeep, if that player has less than half their starting life total, draw a card.")
      ]
    Foldable.traverse_
      (uncurry wanting)
      [ (Scope.empty, "Draw cards equal to the number of cards in your graveyard that are instant cards, sorcery cards, and/or have an Adventure."),
        (Scope.empty, "Draw cards equal to the number of cards you own in exile and in your graveyard that are instant cards, are sorcery cards, and/or have an Adventure."),
        (permanent, "Whenever ~ attacks, any player may pay half their life, rounded up. If a player does, sacrifice ~.")
      ]
    let halves way = roundings (effectsOf ("target player draws half X cards and loses half their life. round " <> way))
    Spec.assertEqWith s "CR 107.1a both up" (halves "up each time.") [Rounding.Up, Rounding.Up]
    Spec.assertEqWith s "CR 107.1a both down" (halves "down each time.") [Rounding.Down, Rounding.Down]
    let short = do
          Ability.Triggered t <- Ability.parse permanent (Text.pack "at the beginning of each player's upkeep, if that player has less than half their starting life total, draw a card.")
          Just (Condition.Compares c) <- [TriggeredAbility.intervening t]
          [Compares.comparison c]
    Spec.assertEqWith s "half itself is not less" short [Comparison.LessThan]
    unread "rounded no way" "you gain half X life and draw half X cards."
    unread "rounded twice" "you gain half X life, rounded up, and draw half X cards. round down each time."
    unread "nothing was discovered" "discover 4. if the discovered artifact's mana value is less than 10, create a number of tapped Treasure tokens equal to the difference."
    unread "no friend was chosen" "each friend puts a +1/+1 counter on each creature they control."

  Spec.it s "reads who did what was done this way, that it was not done, and what is picked or paid for it" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
        unread why text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (read_ Scope.empty text)) 0
        clauses text = do
          Ability.Spell m <- read_ Scope.empty text
          Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
        effects = Foldable.concatMap (Foldable.toList . Clause.effects) . clauses
        named = SlotName.MkSlotName . Text.pack
        creature = Filter.HasCardType CardType.Creature
        yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
    Foldable.traverse_
      (wanting Scope.empty)
      [ -- Who did it.
        "Each player may discard a card. Each player who discarded a card this way draws a card.",
        "Each player may discard a card. Each player who discarded a card this way may search their library for a basic land card, reveal it, put it into their hand, then shuffle.",
        "Each player on your team may discard a card, then each player who discarded a card this way draws a card.",
        "Each player may draw a card, then each player who drew a card this way gains 1 life.",
        "Each player sacrifices a creature of their choice. Each player who sacrificed a creature this way draws two cards.",
        "Each opponent discards a card, then each opponent who didn't discard a nonland card this way loses 3 life.",
        -- That it was not done.
        "Draw a card if you control an artifact. If you don't draw a card this way, you gain 2 life.",
        "You may search your library for a basic land card, reveal it, put it into your hand, then shuffle. If you don't put a card into your hand this way, you gain 2 life.",
        "Look at the top six cards of your library. Put up to two land cards from among them onto the battlefield tapped and the rest on the bottom of your library in a random order. If you put fewer than two lands onto the battlefield this way, proliferate a number of times equal to the difference.",
        -- What was countered.
        "Counter target spell unless its controller pays {3}. If that spell is countered this way, exile it instead of putting it into its owner's graveyard.",
        "Counter target spell. If a permanent spell is countered this way, exile it instead of putting it into its owner's graveyard.",
        "Counter target spell. If an artifact or creature spell is countered this way, put that card onto the battlefield under your control instead of into its owner's graveyard.",
        "Counter target activated or triggered ability. If a permanent's ability is countered this way, destroy that permanent.",
        "Counter all other spells. Draw a card for each spell countered this way.",
        "Counter all spells your opponents control and all abilities your opponents control. You gain 1 life for each spell and ability countered this way.",
        -- What was chosen.
        "Each player chooses a creature type. Destroy all creatures that aren't of a type chosen this way.",
        "Exile all opponents' graveyards. Choose a nonland card exiled this way. You may cast that card for as long as it remains exiled.",
        -- The other card, and whose it was.
        "Each player sacrifices a creature of their choice. If you sacrificed a creature this way, you may return another permanent card from your graveyard to your hand.",
        "Destroy target creature. If a creature you controlled was destroyed this way, draw a card.",
        "Each player exiles all creature cards from their graveyard, then sacrifices all creatures they control, then puts all cards they exiled this way onto the battlefield.",
        -- Prices, and what can't be regenerated.
        "Destroy all Plains. For each land destroyed this way, ~ deals 1 damage to that land's controller unless they pay {2}.",
        "Destroy all nonbasic lands. For each land destroyed this way, its controller may search their library for a basic land card and put it onto the battlefield. Then each player who searched their library this way shuffles.",
        "Destroy target creature unless its controller pays life equal to its toughness. A creature destroyed this way can't be regenerated.",
        "Any player may have ~ deal 6 damage to them. If no one does, destroy all creatures. Creatures destroyed this way can't be regenerated.",
        "Destroy all creatures. They can't be regenerated. If there are seven or more cards in your graveyard, instead destroy all creatures, then draw a card. Creatures destroyed this way can't be regenerated.",
        -- What a card returned is besides, and a number added to a roll (CR 706.2).
        "Return target creature card from your graveyard to the battlefield. That creature is a black Zombie in addition to its other colors and types.",
        "Destroy all creatures, then return a creature card put into a graveyard this way to the battlefield under your control. It's a black Zombie in addition to its other colors and types.",
        "Each player sacrifices a creature of their choice. Roll a d20 and add the toughness of the creature you sacrificed this way. 1\8212\&14 | Draw a card. 15+ | Draw two cards."
      ]
    wanting permanent "At the beginning of each player's upkeep, that player may choose any number of tapped blue creatures they control and pay {4} for each creature chosen this way. If the player does, untap those creatures."
    wanting permanent "When ~ enters, sacrifice it unless it escaped."
    unread "you are not one of several" "Draw a card. Each player who drew a card this way gains 1 life."
    unread "what each did was another thing" "Each player draws a card. Each player who discarded a card this way gains 1 life."
    unread "not all of what each sacrificed" "Each player sacrifices a permanent of their choice. Each player who sacrificed a land this way draws a card."
    unread "nothing was to be drawn" "You gain 2 life. If you don't draw a card this way, you gain 2 life."
    unread "nothing was countered" "Draw a card. If a permanent's ability is countered this way, destroy that permanent."
    unread "nothing was sacrificed" "Each player discards a card. Return another permanent card from your graveyard to your hand."
    unread "no type was chosen" "Destroy all creatures that aren't of a type chosen this way."
    unread "only a card put onto the battlefield is that" "Return target creature card from your graveyard to your hand. That creature is a black Zombie in addition to its other colors and types."
    unread "nothing was destroyed" "Draw a card. For each land destroyed this way, ~ deals 1 damage to that land's controller unless they pay {2}."
    unread "nothing was exiled" "Draw a card. An opponent chooses a nonland card exiled this way. You may cast up to two spells from among the other cards exiled this way without paying their mana costs."
    let asked text = do
          Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- Foldable.concatMap (Foldable.toList . Clause.condition) (clauses text)
          [Count.Type.filter n]
    Spec.assertEqWith s "whose it was" (asked "Destroy target creature. If a creature you controlled was destroyed this way, draw a card.") [yours]
    -- Card data asks who drew, a replaced draw's cards being others (CR 121.6c).
    Spec.assertEqWith s "those who drew" (do Effect.GainLife g <- effects "Each player may draw a card, then each player who drew a card this way gains 1 life."; [PlayerQuantity.player g]) [PlayerRef.EachInSlot (named "drew")]
    Spec.assertEqWith s "those who discarded" (do Effect.Draw d <- effects "Each player may discard a card. Each player who discarded a card this way draws a card."; [Draw.player d]) [PlayerRef.HoldersOfBound Holder.Owner Hop.Itself (named "discarded" NonEmpty.:| [])]
    let diverting text = do
          Effect.Counter c <- effects text
          fmap CounterDestination.only (Foldable.toList (Counter.instead c))
    Spec.assertEqWith s "whatever spell it is" (diverting "Counter target spell unless its controller pays {3}. If that spell is countered this way, exile it instead of putting it into its owner's graveyard.") [Nothing]
    Spec.assertEqWith s "such a spell alone, and a card" (diverting "Counter target spell. If a creature spell is countered this way, put that card onto the battlefield under your control instead of into its owner's graveyard.") [Just (Filter.And [Filter.IsCard, creature])]
    -- CR 400.7: what you sacrificed is another object by now.
    let others text = do
          Effect.MoveToZone m <- effects text
          ObjectRef.ChosenCardInGraveyard c <- [MoveToZone.ref m]
          [ChosenCardInGraveyard.filter c]
    Spec.assertEqWith s "but what you sacrificed" (others "Each player sacrifices a creature of their choice. If you sacrificed a creature this way, you may return another creature card from your graveyard to your hand.") [Filter.And [creature, Filter.Not (Filter.BeforeMove (Filter.And [Filter.IsBound (named "sacrificed"), yours]))]]
    -- Each of those who may is asked for as many as they controlled (CR 608.2h).
    Spec.assertEqWith s "whose lands they were" (fmap Clause.optionality (drop 1 (clauses "Destroy all nonbasic lands. For each land destroyed this way, its controller may search their library for a basic land card and put it onto the battlefield. Then each player who searched their library this way shuffles."))) [Optionality.Optional (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (named "destroyed" NonEmpty.:| [])) MayPass.AllSeatsFirst]
    let regenerable text = do
          Effect.Destroy d <- effects text
          [Destroy.regenerability d]
    Spec.assertEqWith s "what is destroyed instead too" (regenerable "Destroy all creatures. If there are seven or more cards in your graveyard, instead destroy all creatures, then draw a card. Creatures destroyed this way can't be regenerated.") [Regenerability.CantBeRegenerated, Regenerability.CantBeRegenerated]

  Spec.it s "reads what an ability that watches for a turn waits for of what was named before" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        saga = Scope.empty {Scope.permanent = True, Scope.kinds = Set.fromList [Filter.HasCardType CardType.Enchantment, Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga)], Scope.choices = Set.singleton Scope.CardName}
        wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
        modals a = case a of
          Ability.Spell m -> [m]
          Ability.Activated x -> [ActivatedAbility.modal x]
          Ability.Triggered x -> [TriggeredAbility.modal x]
          -- A chapter's symbol, and what it does.
          Ability.Section _ within_ -> foldMap modals within_
          _ -> []
        clausesOf = Foldable.concatMap (Foldable.toList . Mode.clauses) . Modal.modes
        delayed scope text = do
          a <- read_ scope text
          c <- Foldable.concatMap clausesOf (modals a)
          Effect.ArmDelayedTrigger x <- Foldable.toList (Clause.effects c)
          Just (GrantedAbility.Triggered t) <- [ArmDelayedTrigger.ability x]
          pure (c, t)
    Foldable.traverse_
      (uncurry wanting)
      [ -- One of two targets, by whose it is.
        (Scope.empty, "Put a +1/+1 counter on target creature you control. Then it fights target creature an opponent controls. When the creature an opponent controls dies this turn, if you control your commander, you become the monarch."),
        (Scope.empty, "Target creature you control deals damage equal to its power to target creature or planeswalker you don't control. When the permanent you don't control dies this turn, you gain 2 life."),
        -- Attacks and damage.
        (Scope.empty, "Target creature gets +1/+1 until end of turn. Whenever that creature attacks the monarch this turn, it gains double strike and trample until end of turn."),
        (permanent, "{4}, {T}: Whenever target creature deals combat damage to a non-Wall creature this turn, destroy that non-Wall creature. When the targeted creature leaves the battlefield this turn, sacrifice ~. Activate only before blockers are declared."),
        (Scope.empty, "Choose target Wall creature. Whenever that creature is dealt damage by an attacking creature this turn, you gain that much life."),
        (permanent, "{T}, Sacrifice ~: This turn, when target creature you control attacks and isn't blocked, you may gain life equal to its power. If you do, it assigns no combat damage this turn."),
        (permanent, "{2}, {T}: This turn, when target creature you control attacks and isn't blocked, it assigns no combat damage this turn and you put a cube counter on ~."),
        (Scope.empty, "Target creature gains trample until end of turn. Whenever that creature deals combat damage this turn, if ~ was kicked, you gain life equal to that damage."),
        -- Graveyards, and whose.
        (Scope.empty, "Target creature gets +1/-1 until end of turn. When it dies under your control this turn, draw two cards."),
        (permanent, "Sacrifice ~: When target creature is put into your graveyard this turn, return that card to the battlefield."),
        (permanent, "{1}{U}{B}: Whenever a card is put into an opponent's graveyard from anywhere this turn, that player loses 1 life."),
        (Scope.empty, "~ deals 6 damage to target creature. When that creature dies this turn, exile its controller's graveyard."),
        (Scope.empty, "~ deals 2 damage to target creature. When that creature dies this turn, ~ deals 3 damage to the creature's controller."),
        (Scope.empty, "Choose target creature. When that creature dies this turn, you earthbend 4."),
        -- Spells, abilities and how often.
        (saga, "II \8212 Choose a card name."),
        (permanent, "{2}, {T}: When you next activate an exhaust ability that isn't a mana ability this turn, copy it. You may choose new targets for the copy."),
        (permanent, "{T}: Add {C}{C}. When you next cast a spell with {X} in its mana cost or activate an ability with {X} in its activation cost this turn, copy that spell or ability. You may choose new targets for the copy."),
        (permanent, "Whenever another creature you control dies, put a +1/+1 counter on ~. When this ability resolves for the third time this turn, ~ fights up to one target creature you don't control."),
        -- A sentence after that only the event gives a meaning.
        (permanent, "{1}: Whenever a creature you control attacks alone this turn, put three +1/+1 counters on it. It gains trample, lifelink, and indestructible until end of turn.")
      ]
    -- The name one chapter chose, in another.
    let recited = "III \8212 When you cast a spell with the chosen name for the first time this turn, draw two cards."
        ordinals = do
          (_, a) <- delayed saga recited
          TriggerCondition.SpellCast t <- [TriggeredAbility.condition a]
          pure (SpellCast.ordinal t)
    Spec.assertEqWith s "the first of the turn" (ListUtils.nubOrd ordinals) [Just 1]
    Spec.assertBool s (Foldable.any (Foldable.elem (Text.pack recited) . Ability.render (Text.pack Reference.self) saga) (read_ saga recited)) (recited <> ": worded otherwise")
    Spec.assertEqWith s "no name chosen" (Foldable.length (delayed saga {Scope.choices = Set.empty} recited)) 0
    -- A condition that can change is checked as it triggers and as it resolves (CR
    -- 603.4); one that can't is asked once, as the ability is created.
    let checked text = fmap (\(c, t) -> (Maybe.isJust (Clause.condition c), Maybe.isJust (TriggeredAbility.intervening t))) (delayed Scope.empty text)
    Spec.assertEqWith s "a condition that may change" (checked "Choose target creature. When that creature dies this turn, if you control your commander, you gain 2 life.") [(False, True)]
    Spec.assertEqWith s "a condition that can't" (checked "Choose target creature. When that creature dies this turn, if ~ was kicked, you gain 2 life.") [(True, False)]
    -- What "it" is there, the sentence being a part of the ability, and one that
    -- speaks of nothing the event befell being none.
    let within text = fmap (fmap (Foldable.length . Clause.effects) . clausesOf . TriggeredAbility.modal . snd) (delayed permanent text)
    Spec.assertEqWith s "a sentence of the event" (within "{1}: Whenever a creature you control attacks this turn, put a +1/+1 counter on it. It gains trample until end of turn.") [[2]]
    Spec.assertEqWith s "a sentence of its own" (within "{1}: Whenever a creature you control attacks this turn, put a +1/+1 counter on it. You gain 2 life.") [[1]]
    Spec.assertEqWith s "if you do" (within "{1}: When target creature attacks and isn't blocked this turn, you may gain 2 life. If you do, it assigns no combat damage this turn.") [[1, 1]]
    -- Neither target is the opponent's, and no creature was targeted.
    Foldable.for_
      [ "choose target creature you control. when the creature an opponent controls dies this turn, draw a card.",
        "draw a card. when the targeted creature dies this turn, draw a card.",
        "draw a card. when you cast a spell this turn, copy that spell or ability."
      ]
      (\text -> Spec.assertEqWith s (text <> ": unread") (Foldable.length (Ability.parse Scope.empty (Text.pack text))) 0)

  Spec.it s "reads what a number counts" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
    Foldable.traverse_
      (rare Scope.empty)
      [ "Draw a card for each different power among creatures you control.",
        "Draw a card for each different mana value among nonland cards in your graveyard.",
        "Draw a card for each opponent who controls fewer creatures than you.",
        "Draw a card for each opponent who has more cards in hand than you.",
        "Draw a card for each opponent who has more cards in their hand than you.",
        "Draw a card for each opponent who has less life than you.",
        "Draw a card for each opponent who has three or more poison counters.",
        "Draw a card for each player who has lost the game.",
        "Draw a card for each player who discarded a card this turn.",
        "Draw a card for each creature that attacked this turn.",
        "Create X 2/2 green Wolf creature tokens, where X is the number of your opponents with four or more cards in hand.",
        "Search your library for up to X basic land cards, where X is the number of players who control at least two more lands than you. Put those cards onto the battlefield, then shuffle.",
        "Destroy target creature. You gain 1 life for each of its colors.",
        "~ deals damage to target creature equal to the total number of instant and sorcery cards you own in exile and in your graveyard.",
        "~ deals damage to target creature equal to the number of red mana symbols in the mana costs of permanents you control.",
        "~ deals 2 damage to each other player. You gain life equal to the damage dealt this way.",
        "~ deals X damage to target creature and each other creature that shares a color with it. You gain life equal to the damage dealt this way.",
        "Each opponent discards a card. For each opponent who can't, you gain 4 life.",
        "Each player's life total becomes the lowest life total among all players.",
        "Your life total becomes equal to your starting life total.",
        "Up to one target player's life total becomes half their starting life total, rounded down.",
        "Remove all counters from target nonland permanent you control. Draw a card for each counter removed this way.",
        "One or two target creatures each gain haste until end of turn. For each of those creatures, create a Monster Role token attached to it.",
        "Choose any number of target creatures you control. For each of them, create a token that's a copy of that creature, except it has haste.",
        "Choose up to two target creatures you don't control. For each of those creatures, create a token that's a copy of that creature. Those tokens gain haste.",
        "Create two 4/5 green Spirit creature tokens. For each of them, put your choice of a reach counter, a vigilance counter, or a trample counter on it.",
        "For each player, exile up to one target nonland permanent that player controls."
      ]
    Foldable.traverse_
      (rare permanent)
      [ "~'s power and toughness are each equal to the total number of cards in all players' hands.",
        "~'s power and toughness are each equal to half the highest life total among your opponents, rounded up.",
        "~'s power and toughness are each equal to the number of +1/+1 counters on creatures you control.",
        "~'s power is equal to the number of creature cards in all graveyards and its toughness is equal to that number plus 1.",
        "~ gets +2/+2 for each Aura and Equipment attached to it.",
        "~ gets +1/+1 for each oil counter on it.",
        "~ gets +1/+1 for each land you control and each land card in your graveyard.",
        "Each other multicolored creature you control gets +1/+1 for each of its colors.",
        "Creatures you don't control get -1/-1 for each slime counter on them.",
        "~ enters with a +1/+1 counter on it for each different mana cost among nonland cards in your graveyard.",
        "When ~ enters, draw a card for each creature it devoured.",
        "When ~ enters, for each kind of counter on target permanent, put another counter of that kind on it or remove one from it.",
        "Whenever ~ deals combat damage to a player, for each kind of counter on target permanent or player, give that permanent or player another counter of that kind.",
        "Whenever you gain life, put a +1/+1 counter on target creature for each 1 life you gained.",
        "Whenever you lose life, sacrifice a permanent for each 1 life you lost.",
        "Whenever you discard one or more cards, target creature gets +2/+0 until end of turn for each card discarded this way.",
        "Whenever you scry, ~ gets +1/+1 until end of turn for each card looked at while scrying this way.",
        "Whenever you attack, create a Food token for each player being attacked.",
        "Whenever you cast a spell, draw a card for each of that spell's colors.",
        "Whenever you cast a multicolored spell, ~ deals X damage to any target, where X is the number of colors that spell is.",
        "Whenever ~ deals combat damage to a player, create X Treasure tokens, where X is the amount of damage ~ dealt to that player.",
        "Whenever one or more creatures you control deal combat damage to a player, create an X/X green Dinosaur creature token, where X is the amount of damage those creatures dealt to that player.",
        "{T}: For each color among permanents you control, add one mana of that color.",
        "{1}, {T}, Remove all +1/+1 counters from ~: It deals damage to target creature equal to the number of +1/+1 counters removed this way.",
        "Exile a creature card from your graveyard: Put X +0/+1 counters on ~, where X is the exiled card's mana value.",
        "{3}, Tap an untapped creature you control: ~ deals damage equal to the tapped creature's power to any target.",
        "{T}, Discard a card: You gain life equal to the discarded card's mana value.",
        "{T}, Reveal a creature card from your hand: You gain life equal to the revealed card's mana value.",
        "{T}, Sacrifice any number of creatures: Create an X/X black Zombie creature token, where X is the total power of the sacrificed creatures.",
        "Exile a creature you control: You gain life equal to the exiled creature's toughness.",
        "Whenever ~ deals combat damage to a player, that player discards cards equal to the damage.",
        "When ~ dies, exile it. When you do, draw a card."
      ]
    let slot = SlotName.MkSlotName . Text.pack
        clauses scope text = do
          ability <- Ability.parse scope (Text.pack text)
          modal <- case ability of
            Ability.Spell m -> [m]
            Ability.Triggered t -> [TriggeredAbility.modal t]
            _ -> []
          Foldable.toList (Modal.modes modal) >>= Foldable.toList . Mode.clauses
        effects scope text = clauses scope text >>= Foldable.toList . Clause.effects
        drawn scope text = Maybe.mapMaybe (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing) (effects scope text)
        opponents who = Quantity.Count (Count.Type.MkCount (Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent)) who Aggregation.Members)
    Spec.assertEqWith s "a larger hand" (drawn Scope.empty "draw a card for each opponent who has more cards in hand than you.") [opponents (Filter.CardsInZone Zone.Hand (ControlMargin.MoreThanYou 1) (Filter.And []))]
    Spec.assertEqWith s "less life" (drawn Scope.empty "draw a card for each opponent who has less life than you.") [opponents (Filter.HasLife (ControlMargin.FewerThanYou 1))]
    Spec.assertEqWith s "life gained" (drawn permanent "whenever you gain life, draw a card for each 1 life you gained.") [Quantity.InSlot (slot "thatMuch")]
    -- Copies of all of them at once, with no order to ask for (CR 608.2f).
    Spec.assertEqWith s "copies" (Maybe.mapMaybe (\e -> case e of Effect.CreateCopy c -> Just (CreateCopy.original c); _ -> Nothing) (effects Scope.empty "for each of up to two target creatures, create a token that's a copy of it.")) [CopyOriginal.OfObject (ObjectRef.InSlot (slot "target"))]
    Spec.assertEqWith s "a kind of counter for each" (Maybe.mapMaybe (\e -> case e of Effect.PutCounters c -> Just (PutCounters.ref c); _ -> Nothing) (effects Scope.empty "create two 1/1 green elf creature tokens. for each of them, put your choice of a reach counter or a trample counter on it.")) [ObjectRef.InSlot (slot "token")]
    -- It triggers only if the card was exiled (CR 603.12).
    Spec.assertEqWith s "exiled, or not" (fmap Clause.condition (clauses permanent "when ~ dies, exile it. when you do, draw a card.")) [Nothing, Just (Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.Type.OverBound BoundReading.AsBound (slot "exiled")) (Filter.And []) Aggregation.Members)))]

  Spec.it s "reads what objects share, and different names" $ do
    let rare text = inWording Scope.empty {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        aura = Scope.empty {Scope.host = [Text.pack "enchanted creature"], Scope.permanent = True}
    Foldable.traverse_
      (inWording Scope.empty)
      [ "Destroy target enchantment and each other enchantment that shares a color with it.",
        "~ deals 2 damage to target creature and each other creature that shares a color with it.",
        "Exchange control of two target permanents that share a card type.",
        "Return two target creature cards that share a creature type from your graveyard to your hand.",
        "Return up to six target creature cards with different names from your graveyard to the battlefield.",
        "Return any number of permanent cards with different names from your graveyard to the battlefield.",
        "Counter target spell if it shares a color with a creature you control.",
        "Whenever a creature you control attacks, it gets +1/+0 until end of turn for each other attacking creature that shares a creature type with it.",
        "Whenever an opponent casts a creature spell that doesn't share a color with a creature you control, draw a card.",
        "Search your library for up to three enchantment cards with different names, reveal them, put them into your hand, then shuffle.",
        "Search your library for up to two basic land cards that share a land type, put them onto the battlefield tapped, then shuffle.",
        "Whenever ~ attacks, you may search your library for a basic land card that doesn't share a land type with a land you control, put that card onto the battlefield, then shuffle.",
        "Search your library for up to four land cards with different names and reveal them. An opponent chooses two of those cards. Put the chosen cards into your graveyard and the rest into your hand. Then shuffle.",
        "Discard three cards with different names: Draw five cards.",
        "Protection from each color",
        "Protection from each of your opponents",
        "Creatures you control gain lifelink, indestructible, and protection from each color until end of turn.",
        "Choose target permanent you control. Creatures you control gain protection from each of that permanent's colors until end of turn."
      ]
    rare "Each creature gets +1/+1 for each other creature on the battlefield that shares at least one creature type with it."
    rare "Whenever ~ or another nonland permanent you control is put into a graveyard from the battlefield, each opponent sacrifices a permanent of their choice that shares a card type with it."
    inWording aura {Scope.wanted = Just (Text.pack "sacrifice ~: enchanted creature and other creatures that share a creature type with it gain flying until end of turn.")} "Sacrifice ~: Enchanted creature and other creatures that share a creature type with it gain flying until end of turn."
    let modesOf text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          Foldable.toList (Modal.modes m)
        shared f = case f of
          Filter.Shares _ anchor -> [anchor]
          _ -> []
        pair = fmap (fmap (fmap (foldMap (foldMap shared . conjuncts) . TargetSlot.filter)) . Map.toList . Mode.targetSlots) (modesOf "exchange control of two target permanents that share a card type.")
        conjuncts f = case f of
          Filter.And fs -> fs
          _ -> [f]
        slot = SlotName.MkSlotName . Text.pack
    -- CR 601.2c: each is chosen for what it shares with the other.
    Spec.assertEqWith s "a pair" pair [[(slot "target", [Anchor.Bound Nothing (slot "target2")]), (slot "target2", [Anchor.Bound Nothing (slot "target")])]]
    let apart = do
          mode <- modesOf "return up to six target creature cards with different names from your graveyard to the battlefield."
          fmap TargetSlot.together (Map.elems (Mode.targetSlots mode))
    -- CR 201.2b.
    Spec.assertEqWith s "different names" apart [Just (Together.Differing DifferentIn.Names)]
    -- What died is as it last existed (CR 603.10a).
    let mourned = do
          Ability.Triggered t <- Ability.parse Scope.empty (Text.pack "whenever another creature you control dies, each opponent sacrifices a permanent of their choice that shares a card type with it.")
          mode <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          clause <- Foldable.toList (Mode.clauses mode)
          Effect.PlayerSacrifices e <- Foldable.toList (Clause.effects clause)
          foldMap shared (conjuncts (PlayerSacrifices.filter e))
    Spec.assertEqWith s "what died" mourned [Anchor.Bound Nothing (slot "thatDepartedPermanent")]
    let shielded = do
          Ability.Static changes <- Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "each other creature you control has hexproof from each of its colors.")
          ability <- Static.changes changes
          Modification.GainKeyword (Keyword.Hexproof (Just f)) <- NonEmpty.toList (StaticAbility.modifications ability)
          shared f
    -- CR 702.11d.
    Spec.assertEqWith s "its own colors" shielded [Anchor.Evaluated]
    let filters text = do
          mode <- modesOf text
          clause <- Foldable.toList (Mode.clauses mode)
          Effect.Destroy d <- Foldable.toList (Clause.effects clause)
          ObjectRef.EachMatching f <- [Destroy.ref d]
          conjuncts f
        lands trait = [Filter.HasCardType CardType.Land, Filter.Shares trait (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))]
    Spec.assertEqWith s "a land type" (filters "destroy each land that shares a land type with a permanent you control.") (lands Trait.LandType)
    Spec.assertEqWith s "a color" (filters "destroy each land that shares a color with a permanent you control.") (lands Trait.Color)
    let crowns = do
          Ability.Activated x <- Ability.parse aura (Text.pack "sacrifice ~: enchanted creature and other creatures that share a creature type with it gain flying until end of turn.")
          mode <- Foldable.toList (Modal.modes (ActivatedAbility.modal x))
          clause <- Foldable.toList (Mode.clauses mode)
          Effect.ForEach f <- Foldable.toList (Clause.effects clause)
          pure (ForEach.ref f)
    -- The Aura is gone by then, and its host is the one it had.
    Spec.assertEqWith s "a sacrificed Aura's creature" crowns [ObjectRef.HostOfBound (HostOfBound.MkHostOfBound (slot "self") Nothing False)]
    -- CR 702.16h: five abilities.
    let protections = do
          Ability.Keywords ks <- Ability.parse Scope.empty (Text.pack "protection from each color")
          [Foldable.length ks]
    Spec.assertEqWith s "protection from each color" protections [5]

  Spec.it s "reads what a cost, a search or two targets share, and what is shared with a card exiled or a host" $ do
    let slot = SlotName.MkSlotName . Text.pack
        worn = Scope.empty {Scope.host = fmap Text.pack ["equipped creature", "that creature"], Scope.permanent = True}
        permanent = Scope.empty {Scope.permanent = True}
        known = Scope.empty {Scope.known = Scope.Announced, Scope.announced = True}
        rare scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        modes scope text = do
          a <- Ability.parse scope (Text.pack text)
          m <- case a of
            Ability.Spell m -> [m]
            Ability.Activated x -> [ActivatedAbility.modal x]
            Ability.Triggered x -> [TriggeredAbility.modal x]
            _ -> []
          Foldable.toList (Modal.modes m)
        clauses scope = Foldable.concatMap (Foldable.toList . Mode.clauses) . modes scope
        done scope = Foldable.concatMap (Foldable.toList . Clause.effects) . clauses scope
        conjuncts f = case f of
          Filter.And fs -> fs
          _ -> [f]
        shared f = case f of
          Filter.Shares _ anchor -> [anchor]
          _ -> []
        paid text = do
          Ability.Activated x <- Ability.parse permanent (Text.pack text)
          Cost.Type.components (ActivatedAbility.cost x)
        counted c = case c of
          Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> [(Count.Type.scope n, foldMap shared (conjuncts (Count.Type.filter n)))]
          _ -> []
    Foldable.for_
      [ (permanent, "{1}, {T}, Reveal two cards from your hand that share a color: Draw a card."),
        (permanent, "Tap two untapped creatures you control that share a creature type: Draw a card."),
        (known, "Search your library for up to X creature cards with different names that each have mana value X, reveal them, put them into your hand, then shuffle."),
        (permanent, "{4}, {T}: Two target creatures you control that share a creature type can't be blocked this turn."),
        (Scope.empty, "Choose two target creatures that share no creature types. Those creatures fight each other."),
        (worn, "~ can be attached only to a creature with power 3 or greater."),
        (worn, "Creatures that share a color with equipped creature get +1/+1."),
        (permanent, "When ~ enters, target opponent chooses a permanent they control at random and sacrifices it. If a nonland permanent is sacrificed this way, repeat this process."),
        (Scope.empty, "Choose a creature you control. It gains indestructible until end of turn."),
        (permanent, "Whenever you play a land or cast a spell, if it shares a card type with the exiled card, draw a card."),
        (permanent, "Once each turn, you may cast a spell from the top of your library if it shares a card type with a card exiled with ~.")
      ]
      (uncurry inWording)
    rare Scope.empty "Search your library for up to two basic land cards and/or Gate cards, put them onto the battlefield tapped, then shuffle."
    let alike c = case c of
          CostComponent.RevealCardsFromHand r -> [CardsFromHand.sharing r]
          CostComponent.TapPermanents t -> [TapPermanents.sharing t]
          _ -> []
    -- CR 105.2, CR 205.3m.
    Spec.assertEqWith s "revealed cards share a color" (foldMap alike (paid "{1}, reveal two cards from your hand that share a color: draw a card.")) [Just Trait.Color]
    Spec.assertEqWith s "tapped creatures share a type" (foldMap alike (paid "tap two untapped creatures you control that share a creature type: draw a card.")) [Just Trait.CreatureType]
    -- CR 400.7j: one card, not each the source ever exiled; and the target has not
    -- moved when it is asked.
    let wisdom = clauses permanent "{2}, exile a card from your hand: return target card from your graveyard to your hand if it shares a card type with the card exiled this way."
    Spec.assertEqWith s "the card exiled as a cost" (foldMap counted (Maybe.mapMaybe Clause.condition wisdom)) [(Scope.Type.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer)), [Anchor.Bound Nothing (slot "thatExiledCard")])]
    let marshal = do
          e <- done permanent "when ~ enters, you may exile a creature card from your graveyard. when you do, put a +1/+1 counter on each creature you control that shares a creature type with the exiled card."
          Effect.ArmDelayedTrigger _ <- [e]
          pure e
    Spec.assertBool s (not (Foldable.null marshal) && Text.isInfixOf (Text.pack "thatExiledCard") (Text.pack (show marshal))) "what was exiled to do so"
    let worded = do
          Ability.Static changes <- Ability.parse worn (Text.pack "creatures that share a color with equipped creature get +1/+1.")
          a <- Static.changes changes
          Affected.Matching f <- [StaticAbility.affected a]
          foldMap shared (conjuncts f)
    Spec.assertEqWith s "the host" worded [Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate Filter.IsHostOfSource]
    -- One that can't be sacrificed is never offered (CR 608.2d).
    let given text = do
          Effect.PlayerSacrifices p <- done Scope.empty text
          pure (PlayerSacrifices.selection p)
    Spec.assertEqWith s "chosen and sacrificed" (given "each opponent chooses a creature they control and sacrifices it.") [CardSelection.ByChoice]
    Spec.assertEqWith s "at random" (given "each opponent chooses a creature they control at random and sacrifices it.") [CardSelection.AtRandom]
    -- CR 701.14b: two and no fewer.
    Spec.assertEqWith s "up to two" (Foldable.length (done Scope.empty "choose up to two target creatures. those creatures fight each other.")) 0
    -- It is the target that shares with what was chosen.
    let dogs = clauses permanent "{2}{w}, {t}: choose a permanent you control. prevent all combat damage target creature would deal this turn if it shares a color with that permanent."
    Spec.assertEqWith s "what was chosen" (foldMap (fmap snd . counted) (Maybe.mapMaybe Clause.condition dogs)) [[Anchor.Bound Nothing (slot "chosen")]]

  Spec.it s "reads what each player or an opponent chooses" $ do
    let wanting text = inWording Scope.empty {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        slot = SlotName.MkSlotName . Text.pack
        said text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          Foldable.concatMap (Foldable.toList . Mode.allEffects) (Modal.modes m)
        -- What each player does in a loop, and what is done after it.
        looped e = case e of
          Effect.ForEach l -> Foldable.toList (ForEach.body l)
          _ -> []
        mine who = Filter.HeldByBound Holder.Controller (slot who)
    Foldable.for_
      [ "Each player chooses a creature or planeswalker they control, then sacrifices the rest.",
        "Each player chooses any number of creatures they control with total power 4 or less, then sacrifices all other creatures they control.",
        "Each player chooses from among the permanents they control an artifact, a creature, an enchantment, and a land, then sacrifices the rest.",
        "Each player chooses an artifact and a creature from among the nonland permanents they control, then sacrifices the rest.",
        "Each player chooses from the lands they control a land of each basic land type, then sacrifices the rest.",
        "Each player chooses a land they control of each basic land type. Return those lands to their owners' hands.",
        "Each opponent chooses a permanent they control of each permanent type and sacrifices the rest.",
        "Each player chooses a party from among creatures they control, then sacrifices the rest.",
        "Each player chooses a creature they control. Destroy the rest.",
        "Each player chooses three nonland permanents they control. Destroy all other nonland permanents.",
        "Each player chooses a nonland permanent they control. Destroy all nonland permanents not chosen this way.",
        "Each player chooses a nonland permanent and puts a doom counter on it.",
        "Each opponent chooses a creature they control and exiles it.",
        "Each opponent chooses a creature they control. You gain control of those creatures.",
        "Target opponent chooses a creature they control. Other creatures they control can't block this turn.",
        "Target opponent chooses self or others. If that player chooses self, that player discards four cards. If the player chooses others, each of your other opponents discards two cards.",
        "Each player chooses a number of lands they control equal to the number of lands controlled by the player who controls the fewest, then sacrifices the rest. Players discard cards and sacrifice creatures the same way.",
        "Reveal the top three cards of your library. An opponent chooses one of them. Put that card into your graveyard and the rest into your hand.",
        "Look at the top four cards of your library and separate them into a face-down pile and a face-up pile. An opponent chooses one of the piles. Put that pile into your hand and the other into your graveyard."
      ]
      wanting
    -- The greatest is among what the chooser controls, and so is the choice.
    let greatest = do
          e <- take 1 (said "each opponent chooses a creature with the greatest mana value among creatures they control.")
          Effect.ChoosePermanents p <- looped e
          Filter.And fs <- [ChosenPermanents.filter (ChoosePermanents.permanents p)]
          [Foldable.elem (mine "player") fs]
    Spec.assertEqWith s "among creatures they control" greatest [True]
    -- CR 101.4: all choose, then what they chose is exiled at once.
    let exiled = said "each opponent chooses a creature they control and exiles it."
    Spec.assertEqWith s "exiled together" [Foldable.length (Foldable.concatMap looped exiled), Foldable.length exiled] [1, 2]
    -- One permanent two of them chose gets a counter from each.
    let doomed = said "each player chooses a nonland permanent and puts a doom counter on it."
    Spec.assertEqWith s "a counter each" [Foldable.length (Foldable.concatMap looped doomed), Foldable.length doomed] [2, 1]
    -- "The rest" of what opponents chose among is none of yours.
    let spared text = do
          Effect.Sacrifice x <- said text
          ObjectRef.EachMatching (Filter.And fs) <- [SacrificeEffect.ref x]
          [Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)) fs]
    Spec.assertEqWith s "the rest of each opponent's" (spared "each opponent chooses a creature they control, then sacrifices the rest.") [True]
    Spec.assertEqWith s "the rest of each player's" (spared "each player chooses a creature they control, then sacrifices the rest.") [False]
    -- Each of the five is one of "those lands".
    let returned = do
          Effect.MoveToZone m <- said "each player chooses a land they control of each basic land type. return those lands to their owners' hands."
          ObjectRef.EachMatching (Filter.Or fs) <- [MoveToZone.ref m]
          [Foldable.length fs]
    Spec.assertEqWith s "those lands" returned [5]
    -- CR 700.8d: at most one of each type.
    let party = do
          e <- take 1 (said "each player chooses a party from among creatures they control, then sacrifices the rest.")
          Effect.ChoosePermanents p <- looped e
          [ChosenPermanents.count (ChoosePermanents.permanents p)]
    Spec.assertEqWith s "a party" party (replicate 4 (HowMany.UpTo (Just (Quantity.Literal 1))))

  Spec.it s "reads what another player chooses: a target, a card, a word, a mode or a pile" $ do
    let wanting text = inWording Scope.empty {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        slot = SlotName.MkSlotName . Text.pack
        heard = Ability.parse Scope.empty . Text.toLower . Text.pack
        unread why text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (heard text)) 0
        modes a = case a of
          Ability.Spell m -> Foldable.toList (Modal.modes m)
          Ability.Conceded m -> Foldable.toList (Modal.modes m)
          Ability.Triggered t -> Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          _ -> []
        said = Foldable.concatMap (Foldable.toList . Mode.allEffects) . Foldable.concatMap modes . heard
        aimed = Foldable.concatMap (Map.toList . Mode.targetSlots) . Foldable.concatMap modes . heard
        related = Filter.HeldBy Holder.Controller . ControllerRelation.Related
    Foldable.for_
      [ -- A target (CR 601.2c).
        "An opponent chooses target creature they control. Destroy that creature.",
        "At the beginning of each player's upkeep, that player chooses target player who controls more artifacts than they do and is their opponent. The first player may draw a card.",
        "At the beginning of each player's upkeep, that player chooses target player who has more life than they do and is their opponent. The first player may have ~ deal 2 damage to the second player.",
        "At the beginning of each player's upkeep, that player chooses target player who has more cards in hand than they do and is their opponent. The first player may gain 2 life.",
        "At the beginning of each player's upkeep, that player chooses target player whose graveyard has fewer land cards in it than their graveyard does and is their opponent. The first player may draw a card.",
        "Choose two target creatures controlled by the same opponent. That player chooses and sacrifices one of those creatures.",
        -- A card in a graveyard.
        "Target opponent chooses a land card in their graveyard. Put that card onto the battlefield under your control.",
        "Each opponent chooses an artifact card in their graveyard. Put those cards onto the battlefield under your control.",
        "Starting with the next opponent in turn order, each opponent chooses a land card in your graveyard that hasn't been chosen. Return each card chosen this way to the battlefield under your control.",
        "Target opponent chooses a card in your graveyard. You may pay {1}{U}. If you do, repeat this process except that opponent can't choose a card already chosen for ~. Then put the last chosen card into your hand.",
        -- Permanents, in an order or of a neighbor's.
        "Starting with the next opponent in turn order, each player chooses an artifact you don't control. Destroy the chosen artifacts.",
        "Starting with you, each player chooses an artifact and a land from among the permanents controlled by the player to their left. Destroy each permanent chosen this way.",
        -- Cards found (CR 701.23a).
        "Search your library for up to three land cards with different powers and reveal them. An opponent chooses two of those cards. Shuffle the chosen cards into your library and put the rest onto the battlefield.",
        "Search your library for four cards and reveal them. Target opponent chooses one. Put that card into your hand and the rest into your graveyard. Then shuffle.",
        -- Piles (CR 700.3).
        "Target opponent looks at the top five cards of your library and separates them into a face-down pile and a face-up pile. Put one pile into your hand and the other into your graveyard.",
        "Exile up to three target land cards from your graveyard and separate them into two piles. An opponent chooses one of those piles. Put that pile into your hand and the other into your graveyard.",
        -- A word.
        "Each opponent chooses fame or fortune. For each player who chose fortune, you and that player each draw a card.",
        "Target opponent chooses self or others. If that player chooses self, that player loses 2 life.",
        -- A mode (CR 700.2e).
        "An opponent chooses one \8212 \8226 You draw two cards. \8226 That player loses 5 life.",
        "Target player loses all unspent mana."
      ]
      wanting
    let choosers = fmap (\(name, t) -> (name, TargetSlot.chooser t, TargetSlot.filter t)) . aimed
    Spec.assertEqWith
      s
      "an opponent, held to what is theirs"
      (choosers "An opponent chooses target creature they control. Destroy that creature.")
      [(slot "target", Just (SlotChooser.MkSlotChooser (PlayerRef.Relative PlayerRelation.Opponent) (Just (slot "chooser"))), Just (Filter.HeldByBound Holder.Controller (slot "chooser")))]
    Spec.assertEqWith
      s
      "the opponent of the player choosing, not yours"
      (choosers "At the beginning of each player's upkeep, that player chooses target player who has more life than they do and is their opponent. The first player may draw a card.")
      [(slot "target", Just (SlotChooser.MkSlotChooser (PlayerRef.InSlot (slot "thatPlayer")) Nothing), Just (Filter.FromPerspective (FilterPerspective.OfBound (slot "thatPlayer")) (Filter.And [Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent), Filter.HasLife (ControlMargin.MoreThanYou 1)])))]
    Spec.assertEqWith
      s
      "the second is the first's controller's too"
      (foldMap (\(name, t) -> fmap ((,) name) (Foldable.toList (TargetSlot.filter t))) (aimed "Choose two target creatures controlled by the same player. That player sacrifices one of them of their choice."))
      [(slot "target2", Filter.And [Filter.Not (Filter.IsBound (slot "target")), Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself (slot "target")])]
    let orders text = do
          Effect.ForEach f <- said text
          [ForEach.order f]
        nearest = PlayerRef.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.Opponent) Nothing
    Spec.assertEqWith s "you choose last" (orders "Starting with the next opponent in turn order, each player chooses a creature. Destroy the chosen creatures.") [LoopOrder.StartingWith nearest Nothing]
    let kept text = do
          Effect.ForEach f <- said text
          Effect.BindObjects b <- Foldable.toList (ForEach.body f)
          ObjectRef.ChosenCardInGraveyard c <- [BindObjects.objects b]
          [ChosenCardInGraveyard.filter c]
    Spec.assertEqWith s "none twice" (kept "Each opponent chooses a creature card in your graveyard that hasn't been chosen. Return each card chosen this way to the battlefield under your control.") [Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.IsBound (slot "thoseChosenForOthers"))]]
    let left text = do
          Effect.ForEach f <- said text
          Effect.ChoosePermanents c <- Foldable.toList (ForEach.body f)
          [ChosenPermanents.filter (ChoosePermanents.permanents c)]
    Spec.assertEqWith s "of the player on the left" (left "Each player chooses a creature controlled by the player to their left. Destroy the chosen creatures.") [Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.AnyPlayer) (Just (slot "player")))]]
    -- "That player" of a mode is who chose it.
    let losers text = do
          Effect.LoseLife l <- said text
          [LifeLoss.player l]
        conceded = "An opponent chooses one \8212 \8226 You draw two cards. \8226 That player loses 5 life."
    Spec.assertEqWith s "who chose the mode" (losers conceded) [PlayerRef.InSlot (slot "modeChooser")]
    Spec.assertEqWith s "an opponent's choice of mode" (fmap (\a -> case a of Ability.Conceded _ -> True; _ -> False) (heard conceded)) [True]
    Spec.assertEqWith s "each an opponent's" (Foldable.length (filter (Foldable.elem (related PlayerRelation.Opponent) . foldMap (\f -> case f of Filter.And fs -> fs; _ -> [f]) . TargetSlot.filter . snd) (aimed "Choose two target creatures controlled by the same opponent. That player sacrifices one of them of their choice."))) 2
    unread "no one has chosen a target" "The first player may draw a card."
    unread "no two of one player's" "Destroy target creature. That player sacrifices one of them of their choice."
    unread "no such word" "Each opponent chooses fame or fortune. For each player who chose money, you draw a card."
    unread "no words" "For each player who chose fortune, you draw a card."
    unread "said of another" "Each opponent chooses a card in their hand and discards the rest."
    unread "nothing was exiled to part" "Draw a card and separate them into two piles. An opponent chooses one of those piles. Put that pile into your hand and the other into your graveyard."
    unread "not looked at" "Draw a card. Separate them into a face-down pile and a face-up pile. An opponent chooses one of those piles. Put the cards in that pile into your hand and the rest on the bottom of your library in any order."

  Spec.it s "reads numbers a player chooses, and two targets named together" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        heard = Ability.parse standing . Text.pack
        clauses a = do
          mode <- case a of
            Ability.Spell m -> Foldable.toList (Modal.modes m)
            Ability.Triggered t -> Foldable.toList (Modal.modes (TriggeredAbility.modal t))
            _ -> []
          Foldable.toList (Mode.clauses mode)
        duties = Foldable.concatMap (Maybe.mapMaybe (fmap PayGate.obligation . Clause.payGate) . clauses) . heard
        lacking = Foldable.concatMap (Maybe.mapMaybe Clause.ifTaken . clauses) . heard
    Foldable.for_
      [ "As an additional cost to cast ~, you may sacrifice any number of creatures. ~ costs {2} less to cast for each creature sacrificed this way.",
        "As an additional cost to cast ~, you may exile any number of creature cards from your graveyard. ~ costs {2} less to cast for each card exiled this way.",
        "Choose target creature you control and target creature you don't control. Put a +1/+1 counter on the creature you control. Then those creatures fight each other.",
        "You get {E}{E}{E}, then you may pay any amount of {E}. ~ deals that much damage to target creature.",
        "Destroy each permanent that's one or more colors."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "At the beginning of your upkeep, sacrifice a creature other than ~. If you can't, ~ deals 7 damage to you.",
        "At the beginning of your upkeep, exile two cards from your graveyard. If you can't, sacrifice ~ and draw a card.",
        "Whenever ~ becomes blocked by one or more Orcs, draw a card.",
        "Whenever you sacrifice one or more artifacts, draw a card.",
        "When ~ enters, you may pay {1}{W} any number of times. When you pay this cost one or more times, put that many +1/+1 counters on ~.",
        "When ~ dies, you may pay any amount of {R}. When you do, it deals that much damage to any target.",
        "At the beginning of your end step, you may pay one or more {E}. If you do, draw a card.",
        "{T}, Exile any number of cards from your graveyard: Target creature gets -X/-X until end of turn, where X is the number of cards exiled this way."
      ]
      (wanting standing)
    -- Two cards are exiled or neither is; one creature is all that can lack.
    Spec.assertEqWith s "both or neither" (duties "at the beginning of your upkeep, exile two cards from your graveyard. if you can't, draw a card.") [PayObligation.Mandatory]
    Spec.assertEqWith s "one not there" (lacking "at the beginning of your upkeep, sacrifice another creature. if you can't, draw a card.") [IfTaken.Couldnt (pure (ClauseIndex.MkClauseIndex 0))]
    -- An activated ability announces its number as X, and a spell apart from it.
    let announced a = do
          c <- case a of
            Ability.Activated x -> Cost.Type.components (ActivatedAbility.cost x)
            Ability.Additional (Cost.Paid cs) -> cs
            _ -> []
          case c of
            CostComponent.Sacrifice x -> [Sacrifice.count x]
            _ -> []
        slot name = ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack name)))
    Spec.assertEqWith s "activating" (Foldable.concatMap announced (heard "sacrifice any number of creatures: draw a card.")) [slot "X"]
    Spec.assertEqWith s "casting" (Foldable.concatMap announced (Ability.parse Scope.empty (Text.pack "as an additional cost to cast ~, sacrifice any number of creatures."))) [slot "sacrificeCount"]
    -- What another ability asks of is not said by this one.
    Spec.assertEqWith s "life paid" (Foldable.length (heard "when ~ enters, you may pay any amount of life.")) 0

  Spec.it s "reads the rest of \"one or more\", \"any number\" and \"other than\"" $ do
    let wanting scope text = inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text
        standing = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        heard = Ability.parse standing . Text.toLower . Text.pack
        triggered text = do
          Ability.Triggered x <- heard text
          [x]
        effects text = do
          m <- Foldable.concatMap (Foldable.toList . Modal.modes . TriggeredAbility.modal) (triggered text)
          c <- Foldable.toList (Mode.clauses m)
          Foldable.toList (Clause.effects c)
        slot = SlotName.MkSlotName . Text.pack
    Foldable.for_
      [ "Each player other than target player draws a card.",
        "Choose target creature. You get {E}{E}, then you may pay any amount of {E}. The creature gets -1/-1 until end of turn for each {E} paid this way.",
        "Choose target spell. You get {E}{E}, then you may pay any amount of {E}. Counter that spell unless its controller pays {1} for each {E} paid this way.",
        "Choose target spell. Surveil 2, then counter the chosen spell unless its controller pays {1} for each card in your graveyard.",
        "Choose target creature you control and target creature you don't control. If the creature you control entered this turn, put a +1/+1 counter on it. Then those creatures fight each other.",
        "Choose target creature you control and target creature an opponent controls. Each of those creatures deals damage equal to its power to the other.",
        "Choose target creature you don't control. Each creature you control deals damage equal to its power to that creature.",
        "Each Dragon creature you control deals damage equal to its power to target player or planeswalker.",
        "Each creature you control deals damage equal to its power to each opponent.",
        "Target creature you control and target creature an opponent controls each gain indestructible until end of turn.",
        "You may cast ~ as though it had flash if a creature is attacking and a creature is blocking.",
        "Exile target nonland permanent. Each player other than its controller creates a token that's a copy of it.",
        "Create a Mana Crypt token."
      ]
      (wanting Scope.empty)
    Foldable.for_
      [ "Whenever ~ deals combat damage to a player, choose any number \8212 \8226 Draw a card. \8226 You gain 3 life. \8226 Scry 2.",
        "{1}{B}, Exile one or more creature cards from your graveyard: You gain X life, where X is twice the number of cards exiled this way.",
        "{T}, Sacrifice one or more artifacts: Choose a color. Target player adds three mana of the chosen color for each artifact sacrificed this way.",
        "{2}{W}, {T}, Exile one or more other artifacts you control with total mana value X: Return target artifact card with mana value X or less from your graveyard to the battlefield.",
        "{2}: Target player other than ~'s owner gains control of it.",
        "Whenever a creature card is put into your graveyard from anywhere other than the battlefield, put it onto the battlefield.",
        "Whenever you cast a spell during your turn other than your first spell that turn, draw a card.",
        "Whenever a Zombie you control enters, put a +1/+1 counter on it for each other Zombie that entered the battlefield under your control this turn.",
        "At the beginning of combat on your turn, if you control one or more Eggs, draw a card.",
        "Each creature with one or more counters on it can't attack you or planeswalkers you control unless its controller pays {X}, where X is the number of counters on that creature.",
        "Whenever a creature you control with one or more counters on it dies, exile that many cards from the top of your library.",
        "When ~ enters, double the number of each kind of counter on any number of target permanents.",
        "When ~ enters, starting with you, each player chooses up to one permanent with mana value 3 or greater from among permanents your opponents control. Exile those permanents.",
        "When ~ enters, if a source would deal damage to a player or battle this turn, it deals that much damage plus 2 instead.",
        "When ~ enters, each opponent blights 1."
      ]
      (wanting standing)
    -- CR 107.1c: none is a number too.
    Spec.assertEqWith s "any number of modes" (fmap (Modal.selection . TriggeredAbility.modal) (triggered "When ~ enters, choose any number \8212 \8226 Draw a card. \8226 You gain 3 life. \8226 Scry 2.")) [ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 0 3)]
    Spec.assertEqWith s "one or more is not none" (do Ability.Activated x <- heard "Sacrifice one or more artifacts: Draw a card."; drop 1 (Cost.Type.components (ActivatedAbility.cost x))) [CostComponent.VariableAtLeast 1]
    Spec.assertEqWith s "from the battlefield is another matter" (do t <- triggered "Whenever a creature card is put into your graveyard from anywhere other than the battlefield, draw a card."; TriggerCondition.PutIntoZone x <- [TriggeredAbility.condition t]; [Set.member Zone.Battlefield (PutIntoZoneTrigger.from x), Set.member Zone.Library (PutIntoZoneTrigger.from x)]) [False, True]
    -- CR 603.10a: the counters it had, not those of the card it became.
    Spec.assertEqWith s "that many counters" (do Effect.Draw d <- effects "Whenever a creature you control with one or more counters on it dies, draw that many cards."; [Draw.quantity d]) [Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "thatDepartedPermanent") Quantity.ObjectCountersOfAnyKind)]
    Spec.assertEqWith s "nor those of what was put into your graveyard" (do Effect.Draw d <- effects "Whenever a creature you control with one or more counters on it is put into your graveyard from the battlefield, draw that many cards."; [Draw.quantity d]) [Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "thatDepartedPermanent") Quantity.ObjectCountersOfAnyKind)]
    -- That player is still the one whose upkeep it is, not one of the targets.
    Spec.assertEqWith
      s
      "than that player"
      (do t <- triggered "At the beginning of each player's upkeep, any number of target players other than that player each draw cards equal to the number of Curses attached to that player."; m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t)); fmap TargetSlot.filter (Map.elems (Mode.targetSlots m)))
      [Just (Filter.Not (Filter.IsBound (slot "thatPlayer")))]
    Spec.assertEqWith
      s
      "for the counters on what attacks"
      (do Ability.Static x <- heard "Each creature with one or more counters on it can't attack you or planeswalkers you control unless its controller pays {X}, where X is the number of counters on that creature."; fmap AttackCost.perAttacker (RuleAbilities.attackCosts (Static.rules x)))
      [PerCreature.Counted (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (slot "thatAttackingCreature") Quantity.ObjectCountersOfAnyKind))]
    Spec.assertEqWith
      s
      "blocking, not attacking"
      (do t <- triggered "Whenever ~ attacks, if a creature is blocking, draw a card."; Condition.Compares c <- Maybe.maybeToList (TriggeredAbility.intervening t); Quantity.Count n <- [Compares.measured c]; [Count.Type.filter n])
      [Filter.And [Filter.HasCardType CardType.Creature, Filter.IsBlocking Nothing]]
    -- Each deals damage of its own toughness, to the other.
    let dealt = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack "choose target creature you control and target creature an opponent controls. each of those creatures deals damage equal to its toughness to the other.")
          x <- Foldable.toList (Modal.modes m)
          Effect.DealDamage d <- Foldable.concatMap (Foldable.toList . Clause.effects) (Mode.clauses x)
          part <- Foldable.toList (DealDamage.parts d)
          Quantity.Count c <- [DamagePart.quantity part]
          Scope.Type.OverBound _ dealer <- [Count.Type.scope c]
          [(dealer, DamagePart.ref part)]
    Spec.assertEqWith s "each to the other" dealt [(slot "target", ObjectRef.InSlot (slot "target2")), (slot "target2", ObjectRef.InSlot (slot "target"))]
    -- Of each its own counters, not of all of them together.
    Spec.assertEqWith s "doubled apiece" (do Effect.ForEach f <- effects "When ~ enters, double the number of each kind of counter on any number of target permanents."; Effect.PutCountersFrom x <- Foldable.toList (ForEach.body f); [(PutCountersFrom.from x == ForEach.slot f, PutCountersFrom.ref x == ObjectRef.InSlot (ForEach.slot f))]) [(True, True)]
    Spec.assertEqWith s "no player named" (heard "When ~ enters, any number of target players other than that player each draw a card.") []

  Spec.it s "reads about commanders" $ do
    Foldable.for_
      [ "Commander creatures you own have \"{2}, Sacrifice an artifact: Draw a card.\"",
        "Commander creatures you own get +3/+3 and have flying.",
        "Commanders you control have indestructible.",
        "Destroy all noncommander creatures.",
        "{T}: Add one mana of any color in your commander's color identity.",
        "{3}, {T}, Pay life equal to the number of colors in your commanders' color identity: Draw a card.",
        "When ~ enters, put a +1/+1 counter on it for each time you've cast your commander from the command zone this game.",
        "When ~ enters, put your commander into your hand from the command zone.",
        "Whenever your commander enters, you become the monarch.",
        "Whenever you attack with your commander, draw a card.",
        "When you cast your commander, return ~ from your graveyard to the battlefield.",
        "Whenever ~ attacks a player, if no opponent has more life than that player, draw a card.",
        "Flashback {8}. ~ costs {X} less to cast this way, where X is the greatest mana value of a commander you own on the battlefield or in the command zone."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let heard text = Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
        owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
        affected text = do
          Ability.Static x <- heard text
          fmap StaticAbility.affected (Static.changes x)
    -- CR 108.3: owning isn't controlling.
    Spec.assertEqWith s "owned" (affected "Commander creatures you own have flying.") [Affected.Matching (Filter.And [Filter.IsCommander, Filter.HasCardType CardType.Creature, owned])]
    -- CR 903.3d: the zones a commander is asked for in.
    Spec.assertEqWith
      s
      "zones"
      (do Ability.Costing r <- heard "~ costs {X} less to cast, where X is the greatest mana value of a commander you own on the battlefield or in the command zone."; Quantity.Count c <- [CostReduction.perEach r]; [Count.Type.filter c])
      [Filter.And [Filter.IsCommander, owned, Filter.Or [Filter.IsInZone Zone.Battlefield, Filter.IsInZone Zone.Command]]]
    -- CR 702.34a: only the flashback cost is less.
    Spec.assertEqWith
      s
      "this way"
      (do Ability.Joined [_, Ability.Costing r] <- heard "Flashback {8}. ~ costs {X} less to cast this way, where X is your life total."; Maybe.maybeToList (CostReduction.condition r))
      [Condition.Compares (Compares.MkCompares (Quantity.CastUsing (KeywordDesignator.OfKeyword (Keyword.Flashback (Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 8]), Cost.Type.components = []})))) Comparison.AtLeast (Quantity.Literal 1))]
    -- An opponent with as much life is no bar.
    Spec.assertEqWith
      s
      "no more life"
      (do Ability.Triggered t <- heard "Whenever ~ attacks a player, if no opponent has more life than that player, draw a card."; Condition.Compares c <- Maybe.maybeToList (TriggeredAbility.intervening t); [Compares.comparison c])
      [Comparison.AtLeast]

  Spec.it s "reads the conditions few cards share" $ do
    let permanent = Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)}
        naming = permanent {Scope.cited = fmap Text.pack ["Bogbrew Witch.", "Scepter of Empires and Throne of Empires.", "Throne of Empires.", "Groom's Finery is attached to a creature you control.", "Eight-and-a-Half-Tails is on the battlefield."]}
        equipping = naming {Scope.host = [Text.pack "equipped creature"]}
        optional = Scope.empty {Scope.extra = Just (slot "thatBlightCost")}
        costing = Scope.empty {Scope.substitute = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, ManaSymbol.OfType (ManaType.Colored Color.Black)])}
        slot = SlotName.MkSlotName . Text.pack
        read_ scope text = Ability.parse scope (Text.pack text)
        unread why scope text = Spec.assertEqWith s (why <> ": " <> text) (Foldable.length (read_ scope text)) 0
    Foldable.traverse_
      (\(scope, text) -> inWording scope {Scope.wanted = Just (Text.toLower (Text.pack text))} text)
      [ (naming, "When ~ dies, target creature an opponent controls gets -1/-1 until end of turn. That creature gets -4/-4 instead if you control a creature named Bogbrew Witch."),
        (naming, "At the beginning of your upkeep, if a creature named Eight-and-a-Half-Tails is on the battlefield, draw a card."),
        (naming, "~ deals 1 damage to any target. It deals 3 damage instead if you control artifacts named Scepter of Empires and Throne of Empires."),
        (equipping, "Equipped creature gets +2/+0. It gets an additional +0/+2 and has first strike as long as an Equipment named Groom's Finery is attached to a creature you control."),
        -- What was paid.
        (costing, "If the {1}{B} cost was paid, an opponent draws a card. Draw a card."),
        (costing, "If the {1}{B} cost was paid, you draw three cards, then an opponent creates two Treasure tokens and they scry 2. If that cost wasn't paid, you gain 3 life."),
        (optional, "Destroy target creature. If ~'s additional cost was paid, you gain 2 life."),
        (permanent, "When ~ enters, draw a card. If ~'s sneak cost was paid, you gain 2 life."),
        -- What entered, and what was put on it or done with it before.
        (permanent, "Whenever another creature you control enters, if it has greater power or toughness than ~, put a +1/+1 counter on ~."),
        (permanent, "Whenever a creature enters, if it entered from your graveyard or you cast it from your graveyard, draw a card."),
        (permanent, "When ~ enters, if it entered from a graveyard or you cast it from a graveyard, draw a card."),
        (permanent, "Whenever one or more creatures you control enter, if one or more of them entered from a graveyard or was cast from a graveyard, draw a card."),
        (permanent, "Whenever one or more counters are put on a creature you control, if it's the first time counters have been put on that creature this turn, draw a card."),
        (permanent, "Whenever one or more +1/+1 counters are put on another permanent you control, if it's the first time +1/+1 counters have been put on that permanent this turn, draw a card."),
        (permanent, "Whenever a creature you control becomes tapped during your turn, if it's the first time that creature has become tapped this turn, untap it."),
        -- An ability activated, a Ring-bearer chosen, a player attacked.
        (permanent, "Whenever you activate an ability of an artifact, if it isn't a mana ability, you may pay {R}. If you do, copy that ability. You may choose new targets for the copy."),
        (permanent, "Whenever an opponent activates an ability of a creature or land on the battlefield, if it isn't a mana ability, ~ deals 2 damage to that player."),
        (permanent, "Whenever the Ring tempts you, if you chose a creature other than ~ as your Ring-bearer, draw a card."),
        (permanent, "Whenever a creature an opponent controls attacks, if you're the defending player, create a 3/3 red Ogre creature token unless that creature's controller pays {3}."),
        (permanent, "At the beginning of combat on your turn, if you control three or more creatures that each have toughness greater than their power, draw a card."),
        (permanent, "At the beginning of your upkeep, if your devotion to white and black is seven or greater, draw a card."),
        -- What follows them.
        (Scope.empty, "Create a 1/1 white Soldier creature token. If you control an artifact, instead create X of those tokens, where X is the number of artifacts you control."),
        (optional, "Draw a card, then discard a card unless ~'s additional cost was paid."),
        (Scope.empty, "An opponent draws a card.")
      ]
    let clausesOf scope text = do
          a <- read_ scope text
          m <- case a of
            Ability.Spell x -> [x]
            Ability.Triggered x -> [TriggeredAbility.modal x]
            _ -> []
          fmap (Foldable.toList . Mode.clauses) (Foldable.toList (Modal.modes m))
        askedOf scope text = do Ability.Triggered x <- read_ scope text; Maybe.maybeToList (TriggeredAbility.intervening x)
        graveyardOf relation = InZone.MkInZone Zone.Graveyard (PlayerRef.Relative relation)
    -- A mandatory first part is done whatever was paid.
    Spec.assertEqWith s "only the last is excused" (fmap (fmap (Maybe.isJust . Clause.condition)) (clausesOf optional "draw a card, then discard a card unless ~'s additional cost was paid.")) [[False, True]]
    -- Nobody controls the token only made where nobody pays.
    Spec.assertEqWith
      s
      "the attacker's controller"
      (fmap (Maybe.mapMaybe (fmap PayGate.payer . Clause.payGate)) (clausesOf permanent "whenever a creature an opponent controls attacks, if you're the defending player, create a 3/3 red ogre creature token unless that creature's controller pays {3}."))
      [[PlayerRef.HolderOfBound Holder.Controller Hop.Itself (slot "thatAttackingCreature")]]
    -- CR 400.7: of what entered, and of whose graveyard.
    Spec.assertEqWith
      s
      "from yours alone"
      (do Condition.Any cs <- askedOf permanent "whenever a creature enters, if it entered from your graveyard or you cast it from your graveyard, draw a card."; Condition.Compares c <- cs; Quantity.AgainstSlot x <- [Compares.measured c]; Monad.guard (AgainstSlot.slot x == slot "became"); Quantity.EnteredFrom z <- [AgainstSlot.quantity x]; pure (InZone.player z))
      [InZone.player (graveyardOf PlayerRelation.You)]
    -- CR 603.4: both are asked again as it resolves.
    Spec.assertEqWith s "the turn and the first time" (do Condition.All cs <- askedOf permanent "whenever a creature you control becomes tapped during your turn, if it's the first time that creature has become tapped this turn, untap it."; pure (Foldable.length cs)) [2]
    -- CR 201.2b: two of one name are not one of each.
    Spec.assertEqWith
      s
      "one of each name"
      (do [c, _, _] <- clausesOf naming "~ deals 1 damage to any target. it deals 3 damage instead if you control artifacts named scepter of empires and throne of empires."; Effect.BindAmount b <- Foldable.toList (Clause.effects c); Quantity.Count n <- [BindAmount.quantity b]; pure (Count.aggregation n))
      [Aggregation.Distinct DistinctOf.Names]
    unread "that is not what it costs instead" costing "if the {2}{b} cost was paid, draw a card."
    unread "it costs nothing else" Scope.empty "if the {1}{b} cost was paid, draw a card."
    unread "it is of a creature" permanent "whenever one or more counters are put on a creature you control, if it's the first time counters have been put on that permanent this turn, draw a card."
    unread "nothing attacked" permanent "whenever a creature an opponent controls enters, if you're the defending player, draw a card."
    unread "one entered" permanent "whenever a creature enters, if one or more of them entered from a graveyard or was cast from a graveyard, draw a card."

  Spec.it s "reads what a player did this turn" $ do
    Foldable.for_
      [ "Draw a card for each spell you've cast this turn.",
        "~ deals X damage to target creature, where X is 2 plus the number of other spells you've cast this turn.",
        "Draw a card for each creature spell you've cast from anywhere other than your hand this turn.",
        "Draw a card for each other instant and sorcery spell you've cast this turn.",
        "Target opponent loses life equal to the amount of life they lost this turn.",
        "You gain life equal to the total amount of life your opponents lost this turn.",
        "You gain X life, where X is the amount of life you gained this turn.",
        "You gain X life, where X is the total amount of noncombat damage dealt to your opponents this turn.",
        "Draw cards equal to the number of cards target opponent discarded this turn.",
        "Draw cards equal to the number of opponents who were dealt combat damage this turn.",
        "Draw a card for each opponent you attacked this turn.",
        "Draw a card for each opponent who lost life this turn.",
        "Draw a card for each card you've discarded this turn.",
        "You gain X life, where X is the number of permanents you've sacrificed this turn.",
        "You gain X life, where X is the number of tokens you created this turn.",
        "Target player who lost life this turn loses 1 life.",
        "~ deals 4 damage to target player who attacked this turn.",
        "~ costs {1} less to cast for each spell your opponents have cast this turn.",
        "~ costs {1} less to cast for each creature you attacked with this turn.",
        "Draw a card if you've cast another blue spell this turn."
      ]
      (inWording Scope.empty)
    Foldable.for_
      [ "~ has hexproof as long as you haven't cast a spell this turn.",
        "~ has flying as long as an opponent was dealt noncombat damage this turn.",
        "~ has haste as long as you've discarded a card this turn.",
        "~ has deathtouch as long as you've surveilled this turn.",
        "~ has menace as long as you sacrificed a permanent this turn.",
        "~ has trample as long as you've put one or more +1/+1 counters on a creature this turn.",
        "~ has vigilance as long as you attacked with three or more Merfolk this turn.",
        "At the beginning of your end step, if you didn't attack with a creature this turn, sacrifice ~.",
        "At the beginning of your end step, if an opponent was dealt 3 or more damage this turn, draw a card.",
        "At the beginning of your end step, if you created a token this turn, draw a card.",
        "At the beginning of your end step, you may pay {X}. If you do, you gain X life. X can't be greater than the number of creatures you control.",
        "Whenever you cast a creature spell, copy it for each other creature spell you've cast before it this turn.",
        -- The creature returned, not the card it was.
        "Whenever another creature dies, return that card to the battlefield under your control. Tap that creature.",
        "At the beginning of each player's end step, if that player didn't cast a creature spell this turn, you gain 1 life.",
        "At the beginning of each end step, each opponent loses life equal to the amount of life that player lost this turn."
      ]
      (inWording Scope.empty {Scope.permanent = True, Scope.kinds = Set.singleton (Filter.HasCardType CardType.Creature)})
    let effects text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          c <- Foldable.concatMap (Foldable.toList . Mode.clauses) (Modal.modes m)
          Foldable.toList (Clause.effects c)
        gained text = do
          Effect.GainLife g <- effects text
          pure (PlayerQuantity.quantity g)
        windows text = do
          Quantity.Count n <- gained text
          Scope.Type.InHistory (EventShape.SpellCast w) <- [Count.Type.scope n]
          pure w
    -- "Other" is than the spell asking, or a copy of it (CR 707.10).
    Spec.assertEqWith s "other spells" (windows "You gain X life, where X is the number of other spells you've cast this turn.") [CastWindow.OtherThanEvaluated]
    Spec.assertEqWith s "every spell" (windows "You gain X life, where X is the number of spells you've cast this turn.") [CastWindow.ThisTurn]
    -- What several lost is added up, and what one of them lost is their own.
    let lost who = Quantity.LifeChanged (LifeTally.MkLifeTally who LifeDirection.Lost WhichTurn.ThisTurn)
    Spec.assertEqWith s "added up" (gained "You gain life equal to the total amount of life your opponents lost this turn.") [Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Total (lost PlayerRef.Candidate)}]
    let parted = do
          Effect.LoseLife l <- effects "Each opponent loses life equal to the amount of life they lost this turn."
          pure (LifeLoss.quantity l)
    Spec.assertEqWith s "their own" parted [lost PlayerRef.Candidate]
    let compared = do
          Ability.Triggered t <- Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "at the beginning of your end step, if you didn't attack with a creature this turn, draw a card.")
          Foldable.toList (TriggeredAbility.intervening t)
    Spec.assertEqWith s "never" compared [Comparing.compares (Quantity.AttackersDeclaredThisTurn Reference.you) Comparison.Exactly 0]

  -- Card data counts the spells or keeps the player's tally of them.
  Spec.it s "takes a player's spells this turn by either name" $ do
    let value = Meaning.object
        written = Meaning.settled . Maybe.fromMaybe [] . Meaning.fields
        tally who extra = written (Meaning.tagged "SpellsCast" (value (("player", who) : extra)))
        cast f = written (Meaning.tagged "Count" (value [("aggregation", Meaning.tag "Members"), ("filter", f), ("scope", Meaning.tagged "InHistory" (Meaning.tagged "SpellCast" (Value.string "ThisTurn")))]))
        whose relation = Meaning.tagged "HeldBy" (value [("holder", Value.string "Controller"), ("relation", Value.string relation)])
        you = Meaning.tagged "InSlot" (Value.string "you")
    Spec.assertEqWith s "yours" (tally you []) (cast (whose "You"))
    Spec.assertEqWith s "opponents'" (tally (Meaning.tagged "Relative" (Value.string "Opponent")) []) (cast (whose "Opponent"))
    Spec.assertBool s (tally you [("turn", Value.string "LastTurn")] /= cast (whose "You")) "another turn's"

  -- Card data keeps the number of things done or the things, and asks after either.
  Spec.it s "takes a number of things done for a count of them" $ do
    let value = Meaning.object
        creature = Meaning.tagged "HasCardType" (Value.string "Creature")
        white = Meaning.tagged "HasColor" (Value.string "White")
        both = Meaning.tagged "And" (Value.array [creature, white])
        destroy extra = Meaning.tagged "Destroy" (value (("ref", Meaning.tagged "EachMatching" creature) : extra))
        gain q = Meaning.tagged "GainLife" (value [("quantity", q)])
        count f = Meaning.tagged "Count" (value [("aggregation", Meaning.tag "Members"), ("filter", f), ("scope", Meaning.tagged "OverBound" (Value.string "gone"))])
        things = ("permanents", Meaning.tagged "Destroyed" (Value.string "gone"))
        number = [destroy [("slot", Value.string "gone")], gain (Meaning.tagged "InSlot" (Value.string "gone"))]
        same a b = Meaning.canonical (Meaning.wrought (Value.array a)) == Meaning.canonical (Meaning.wrought (Value.array b))
    Spec.assertBool s (same number [destroy [things], gain (count (Meaning.tagged "And" (Value.array [])))]) "a number"
    Spec.assertBool s (same number [destroy [things], gain (count creature)]) "what the instruction says already"
    Spec.assertBool s (not (same number [destroy [things], gain (count both)])) "some of them"
    Spec.assertBool s (not (same number [destroy [("permanents", Meaning.tagged "Died" (Value.string "gone"))], gain (count creature)])) "only those put into a graveyard"
    -- CR 614.6: the number is of those destroyed, wherever each went.
    let dead = destroy [("permanents", Meaning.tagged "Died" (Value.string "gone"))]
        counted = destroy [("permanents", Meaning.tagged "Died" (Value.string "gone")), ("slot", Value.string "number")]
    Spec.assertBool s (not (same [counted, gain (Meaning.tagged "InSlot" (Value.string "number"))] [dead, gain (count creature)])) "more destroyed than put there"

  -- What an effect says cannot be done to a permanent is not offered (CR 608.2d),
  -- so a pick that does not say what it is for is another thing.
  Spec.it s "takes a pick and what is done to it for one instruction" $ do
    let value = Meaning.object
        slot = Meaning.tagged "InSlot" (Value.string "chosen")
        picks = value [("filter", Meaning.tagged "HasCardType" (Value.string "Land"))]
        apart act zone = Value.array [Meaning.tagged "ChoosePermanents" (value (act <> [("permanents", picks), ("slot", Value.string "chosen")])), Meaning.tagged "MoveToZone" (value [("ref", slot), ("zone", Value.string zone)])]
        within zone = Value.array [Meaning.tagged "MoveToZone" (value [("ref", Meaning.tagged "ChosenPermanents" picks), ("zone", Value.string zone)])]
        same a b = Meaning.seized a == b
        exile = [("act", Value.string "Exile")]
    Spec.assertBool s (same (apart [] "Hand") (within "Hand")) "returned"
    Spec.assertBool s (same (apart exile "Exile") (within "Exile")) "exiled"
    Spec.assertBool s (not (same (apart [] "Exile") (within "Exile"))) "exiled, but not picked for it"
    Spec.assertBool s (not (same (Value.array [apart [] "Hand", slot]) (Value.array [within "Hand", slot]))) "named after"

  -- "You may" pick any number asks nothing that picking none does not answer,
  -- unless something is done whatever the number.
  Spec.it s "takes any number you may pick for any number" $ do
    let upTo = Meaning.object [("count", Meaning.tag "UpTo")]
        tap picks = Meaning.tagged "Tap" (Meaning.object [("ref", Meaning.tagged "ChosenPermanents" picks), ("tapped", Value.string "tapped")])
        gain = Meaning.tagged "GainLife"
        tally = Meaning.tagged "BoundCount" (Value.string "tapped")
    Spec.assertBool s (Meaning.unbound [tap upTo, gain tally]) "for each"
    Spec.assertBool s (not (Meaning.unbound [tap upTo, gain (Meaning.tagged "Literal" (Value.integer 1))])) "whatever the number"
    Spec.assertBool s (not (Meaning.unbound [tap (Meaning.object []), gain tally])) "one"

  -- CR 713.1a, CR 713.1b: the text names the melded permanent, and what it is
  -- comes from the record or the card data.
  Spec.it s "reads what melds a pair, given what they make" $ do
    let own = (Oracle.Face.bare (CardName.MkCardName (Text.pack "Zyx, Half")) Nothing Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty) {Face.oracleText = Just (Text.pack "At the beginning of your end step, if you both own and control Zyx and a creature named Wuv, Fearless l'Cie, exile them, then meld them into Zyx, Whole.")}
        whole text = Oracle.Face.bare (CardName.MkCardName (Text.pack "Zyx, Whole")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) []) Nothing Nothing Map.empty
        two = Just (Text.pack "2")
        reading pair = Reading.card (fmap (\text -> (whole text, two, two)) pair) (Layout.Meld (CardName.MkCardName (Text.pack "Wuv")), [(own, two, two)])
        results card = do
          face <- Foldable.toList (Card.faces card)
          made <- Melding.results face
          fmap (Map.keys . Face.keywords) (Foldable.toList (Card.faces made))
    Spec.assertEqWith s "what they make" (fmap results (reading (Just "Flying"))) (Right [[Keyword.Flying]])
    Spec.assertEqWith s "what they make, not read" (Bifunctor.first Foldable.toList (Monad.void (reading (Just "Win the game twice.")))) (Left [Text.pack "not read: >>>win the game twice."])
    Spec.assertBool s (Either.isLeft (reading Nothing)) "nothing said of what they make"

  Spec.it s "reads no pair melded where none was asked for" $
    Foldable.for_
      [ "Exile them.",
        "Exile them, then meld them into Brisela, Voice of Nightmares.",
        "If you control ~ and a creature named Bruna, the Fading Light, exile them."
      ]
      (\text -> Spec.assertEqWith s text (Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))) [])

  -- Digital-only, so Arena's own text is the authority: a card named or in a
  -- spellbook is one of the reference's (CR 108.1) by its name.
  Spec.it s "reads cards conjured, drafted, sought and heisted" $
    Foldable.for_
      [ "Conjure a card named Ornithopter into your hand.",
        "Conjure a card named ~ into your graveyard.",
        "Conjure four cards named Lightning Bolt into your library, then shuffle.",
        "Conjure two cards named Mishra's Foundry onto the battlefield tapped.",
        "Conjure a card named Ragavan, Nimble Pilferer onto the battlefield tapped and attacking.",
        "Conjure a card named Flametongue Kavu into the top eight cards of your library at random.",
        "Conjure a card named Calim, Djinn Emperor into your library seventh from the top.",
        "Conjure a random creature card with mana value 3 onto the battlefield.",
        "Conjure a duplicate of target creature card in an opponent's graveyard into your hand. The duplicate perpetually gains haste.",
        "Conjure a duplicate of each of up to two target creatures into your hand. The duplicates perpetually get +1/+1.",
        "Conjure a random card from ~'s spellbook into your hand. It perpetually gains prismatic.",
        "Conjure a card of your choice from ~'s spellbook onto the battlefield.",
        "Draft a card from ~'s spellbook.",
        "Draft a card from ~'s spellbook and exile it. Until end of turn, you may cast that card.",
        "Draft a card from ~'s spellbook twice, then put those cards onto the battlefield.",
        "Target opponent conjures a card named Ornithopter into their hand.",
        "Seek a nonland card.",
        "Seek two creature cards with mana value 3 or less.",
        "Seek a land card and put it onto the battlefield tapped.",
        "Seek a card. Discard that card at the beginning of the next end step.",
        "Heist target opponent's library.",
        "Heist target opponent's library twice.",
        "Discard a card, then heist target opponent's library."
      ]
      (\text -> inWording Scope.empty {Scope.cited = drop 1 (Text.splitOn (Text.pack "named ") (Text.pack text)), Scope.title = Text.pack "Big Spender", Scope.spellbook = fmap (CardName.MkCardName . Text.pack) ["Gilded Lotus", "Golden Egg"]} text)

  -- Said again only of the text it is in, which alone has the name.
  Spec.it s "reads a spellbook with a name of its own as the source's" $ do
    let scope = Scope.empty {Scope.spellbook = fmap (CardName.MkCardName . Text.pack) ["Gilded Lotus", "Golden Egg"]}
        named = Text.pack "conjure a card of your choice from the planets spellbook onto the battlefield."
        read_ = Ability.parse scope named
    Spec.assertEqWith s "the source's" read_ (Ability.parse scope (Text.pack "conjure a card of your choice from ~'s spellbook onto the battlefield."))
    Spec.assertBool s (Foldable.any (Foldable.elem named . fmap Text.toLower . Ability.render (Text.pack Reference.self) scope {Scope.wanted = Just named}) read_) "worded otherwise"

  Spec.it s "reads nothing drafted from a spellbook not told of" $
    Spec.assertEq s (Ability.parse Scope.empty (Text.pack "draft a card from ~'s spellbook.")) []

  Spec.it s "reads what is changed perpetually" $
    Foldable.for_
      [ "Target creature perpetually gets -2/-0.",
        "Target creature you control perpetually gets +1/+1 and gains reach and trample.",
        "Target creature perpetually loses all abilities.",
        "Creature cards in your graveyard perpetually get +1/+1.",
        "Nontoken creatures you control perpetually gain double team.",
        "Creatures you control and creature cards in your hand, library, and graveyard perpetually get +1/+1.",
        "Nonland cards in your hand with mana value 3 or less perpetually gain \"This spell costs {1} less to cast.\"",
        "Each permanent card in your hand perpetually becomes an artifact in addition to its other types.",
        "A random land card in your library perpetually gains \"Whenever this land becomes tapped, draw a card.\"",
        "All creature cards you own perpetually get +1/+0.",
        "Choose a creature card in your hand. It perpetually gets +1/+1 and gains \"You may pay {W} rather than pay this spell's mana cost.\"",
        "Return target creature to its owner's hand. It perpetually gets +1/+1.",
        "Cards you own named ~ intensify.",
        "Draw a card. You get a one-time boon with \"When you cast a creature spell, it perpetually gets +1/+0.\"",
        "Target opponent gets a one-time boon with \"When you cast a noncreature spell, draw a card.\"",
        "You get a two-time boon with \"Whenever you cast a creature spell, draw a card.\"",
        "You get a twelve-time boon with \"Whenever you cast a creature spell, draw a card.\""
      ]
      ( \text -> do
          -- A quoted ability's own object is called what it is.
          let scope = Scope.empty {Scope.title = Text.pack "X"}
              read_ = Ability.parse scope (Text.replace (Text.pack "this land") (Text.pack "~") (Text.replace (Text.pack "this spell") (Text.pack "~") (Text.toLower (Text.pack text))))
          Spec.assertEqWith s text (Foldable.length read_) 1
          Spec.assertBool s (Foldable.all (Foldable.elem (Text.pack text) . Ability.render (Text.pack Reference.self) scope) read_) (text <> ": worded otherwise")
      )

  -- CR 400.7: what a hand holds is another object than what was returned to it.
  Spec.it s "reads a perpetual change of what was moved as of the card it became" $ do
    let slots text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.pack text)
          e <- Foldable.concatMap (Foldable.toList . Mode.allEffects) (Modal.modes m)
          case e of
            Effect.MoveToZone x -> [Left (MoveToZone.ref x, MoveToZone.slot x)]
            Effect.ModifyTarget x -> [Right (ModifyTarget.ref x)]
            _ -> []
        became = SlotName.MkSlotName (Text.pack "handed")
    Spec.assertEqWith s "returned" (slots "return target creature to its owner's hand. it perpetually gets +1/+1.") [Left (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")), Just became), Right (ObjectRef.InSlot became)]
    Spec.assertEqWith s "not moved" (slots "tap target creature. it perpetually gets +1/+1.") [Right (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))]
    Spec.assertEqWith s "the source" (Ability.parse Scope.empty {Scope.permanent = True} (Text.pack "{r}: return ~ from your graveyard to the battlefield. ~ perpetually gets +1/+1.")) []

  -- What is done to cards in hands and libraries perpetually, or on the way to it.
  Spec.it s "reads what becomes of cards chosen, sought and returned" $
    Foldable.for_
      [ "Exile the bottom creature card of your library.",
        "Seek two cards. You may shuffle them into your library. If you do, seek two cards.",
        "Exile target creature you control. It perpetually gets +1/+1.",
        "Return target card from your graveyard to your hand. If it's a creature card, it perpetually gets +1/+1.",
        "Choose up to two creature cards in your hand. They perpetually gain flying.",
        "You may choose a creature card in your hand. If you do, it perpetually gets +1/+1. Otherwise, draw a card."
      ]
      (inWording Scope.empty)

  -- CR 608.2c: a spell's paragraph after its modes is done whichever is chosen.
  Spec.it s "reads a paragraph after a spell's modes as part of none of them" $ do
    let modal text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          [(fmap (Foldable.length . Mode.clauses) (Foldable.toList (Modal.modes m)), Foldable.length (Modal.shared m))]
        modes = "Choose one \8212 \8226 Draw a card. \8226 You gain 3 life."
    Spec.assertEqWith s "a paragraph of its own" (modal (modes <> "\nProliferate.")) [([1, 1], 1)]
    Spec.assertEqWith s "a sentence more of the last mode" (fmap snd (modal (modes <> " Proliferate."))) [0]
    inWording Scope.empty (modes <> "\nProliferate.")

  -- CR 113.10b: each is named for its event, so that neither is lost with the
  -- other.
  Spec.it s "names a triggered ability that its source loses for its event" $ do
    let names text = do
          Ability.Triggered t <- Ability.parse Scope.empty {Scope.permanent = True} (Text.toLower (Text.pack text))
          [fmap AbilityName.unwrap (TriggeredAbility.name t)]
    Spec.assertEqWith s "a cast" (names "When you cast ~, draw a card and ~ perpetually loses this ability.") [Just (Text.pack "castTrigger")]
    Spec.assertEqWith s "an entry" (names "When ~ enters, draw a card and ~ perpetually loses this ability.") [Just (Text.pack "trigger")]
    Spec.assertEqWith s "one it keeps" (names "When ~ enters, draw a card.") [Nothing]

  -- CR 706.3a: what follows a line of a table is part of it until the next line.
  Spec.it s "reads a table of results by its lines" $ do
    let conditioned text = do
          Ability.Spell m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          Foldable.concatMap (fmap (Maybe.isJust . Clause.condition) . Foldable.toList . Mode.clauses) (Modal.modes m)
        artifact text = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Artifact) []) Nothing Nothing Map.empty
    Spec.assertEqWith s "the clauses" (conditioned "Roll a d20. 1\8212\&9 | You may draw a card. You gain 2 life. 10\8212\&20 | Draw a card.") [False, True, True, True]
    Spec.assertEqWith s "a table" (Foldable.length (Oracle.passages (artifact "{T}: Roll a d20.\n1\8212\&9 | Draw a card.\n10\8212\&20 | You gain 2 life."))) 1
    Spec.assertEqWith s "a station symbol" (Foldable.length (Oracle.passages (artifact "Flying\n8+ | Haste"))) 2

  -- CR 608.2d: what a spell or ability has chosen as it resolves is its own, and
  -- no other's.
  Spec.it s "reads a quality chosen as it resolves" $ do
    Foldable.for_
      [ "Choose a color. Creatures you control gain protection from the chosen color until end of turn.",
        "Choose a color. Destroy all creatures of that color.",
        "Choose a color, then you gain 1 life for each permanent of that color.",
        "Choose a creature type. Draw a card for each permanent you control of that type.",
        "Choose a creature type. Destroy all creatures that aren't of the chosen type.",
        "Choose a creature type other than Wall. Target creature becomes that type until end of turn.",
        "Choose a basic land type. Each land you control becomes that type until end of turn.",
        "Choose a card type. Target opponent reveals their hand. ~ deals 3 damage to that player for each card of the chosen type revealed this way.",
        "Choose a nonland card name. Target player reveals their hand and discards all cards with that name.",
        "Choose a card name. Search target opponent's graveyard, hand, and library for up to four cards with that name and exile them. Then that player shuffles.",
        "Choose a card name, then reveal a card at random from your hand. If that card has the chosen name, ~ deals 2 damage to any target.",
        "Creatures of the creature type of your choice get +2/+2 and gain trample until end of turn.",
        "Return all permanents of the color of your choice to their owners' hands."
      ]
      (inWording Scope.empty)
    let read_ scope text = Ability.parse scope (Text.toLower (Text.pack text))
        entered = Scope.empty {Scope.permanent = True, Scope.choices = Set.singleton Scope.Color}
    Foldable.for_
      [ "Destroy all creatures of that color.",
        "Choose a creature type. Destroy all creatures of that color.",
        -- Chosen before anything resolves (CR 601.2c).
        "Destroy target creature of the color of your choice."
      ]
      (\text -> Spec.assertEqWith s text (read_ Scope.empty text) [])
    -- "The chosen color" would be either.
    Spec.assertEqWith s "a source that chose a color as it entered" (read_ entered "When ~ enters, choose a color. Destroy all creatures of the chosen color.") []
    Spec.assertEqWith s "of what it chose as it entered" (read_ entered "When ~ enters, destroy all creatures of that color.") []
    inWording entered "When ~ enters, choose a creature type. Destroy all creatures of that type."

  -- CR 614.1c, CR 614.12c.
  Spec.it s "reads a price for entering untapped, and what a word chosen names" $ do
    Foldable.for_
      [ "As ~ enters, you may pay 2 life. If you don't, ~ enters tapped.",
        "As ~ enters, you may reveal an Island or Mountain card from your hand. If you don't, ~ enters tapped.",
        "As ~ enters, you may behold a Jace. If you don't, ~ enters tapped."
      ]
      (inWording Scope.empty {Scope.permanent = True})
    let khans = Scope.empty {Scope.permanent = True, Scope.choices = Set.singleton (Scope.Word (fmap Text.pack ["Khans", "Dragons"]))}
        anchored text = do
          Ability.Static x <- Ability.parse khans (Text.toLower (Text.pack text))
          fmap StaticAbility.condition (Static.changes x)
        chosen n = Just (Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly (Quantity.Literal n)))
    Foldable.for_ ["\8226 Khans \8212 At the beginning of your upkeep, draw a card.", "\8226 Dragons \8212 Creatures you control get +1/+0."] (inWording khans)
    Spec.assertEqWith s "the first" (anchored "\8226 Khans \8212 At the beginning of your upkeep, draw a card.") [chosen 1]
    Spec.assertEqWith s "the second" (anchored "\8226 Dragons \8212 At the beginning of your upkeep, draw a card.") [chosen 2]
    Spec.assertEqWith s "neither" (anchored "\8226 Abzan \8212 At the beginning of your upkeep, draw a card.") []

  -- CR 702.96a: "each" for every "target", which the data holds beside it.
  Spec.it s "reads what overload changes a text to" $ do
    let scope = Scope.empty {Scope.overloaded = True}
        effects text = do
          Ability.Spell m <- Ability.parse scope (Text.toLower (Text.pack text))
          mode <- Foldable.toList (Modal.modes m)
          fmap (\c -> (Clause.condition c, Foldable.toList (Clause.effects c))) (Foldable.toList (Mode.clauses mode))
        used comparison n = Just (Condition.Compares (Compares.MkCompares (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Overload)) comparison (Quantity.Literal n)))
        destroying ref = Effect.Destroy Destroy.MkDestroy {Destroy.ref = ref, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}
        drawing = Effect.Draw Draw.MkDraw {Draw.player = PlayerRef.Relative PlayerRelation.You, Draw.quantity = Quantity.Literal 1, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}
    Spec.assertEqWith
      s
      "each text beside the other"
      (effects "Destroy target artifact.")
      [ (used Comparison.Exactly 0, [destroying (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))]),
        (used Comparison.AtLeast 1, [destroying (ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact))])
      ]
    Spec.assertEqWith s "a text it leaves alone" (effects "Draw a card.") [(Nothing, [drawing])]
    Foldable.for_
      [ "Counter target spell you don't control.",
        "Target creature you don't control gets -2/-0 until end of turn and attacks this turn if able.",
        "Target creature you control gets +1/+0 until end of turn and can't be blocked this turn.",
        "Choose target artifact creature you control. For each creature chosen this way, create a token that's a copy of it."
      ]
      (inWording scope)
    -- "Exchange control of two each creatures."
    Spec.assertEqWith s "a changed text not read" (Ability.stopping scope (Text.pack "exchange control of two target creatures.")) ([], Text.pack " target creatures.")

  -- CR 700.2h, CR 702.172a, CR 702.183a.
  Spec.it s "reads the cost of each mode" $ do
    let priced text = do
          Ability.Priced costs m <- Ability.parse Scope.empty (Text.toLower (Text.pack text))
          pure (fmap Cost.Type.mana costs, Modal.selection m, Foldable.length (Modal.modes m))
        generic n = Just (ManaCost.MkManaCost [ManaSymbol.Generic n])
        spree = "+ {1} \8212 Draw a card. + {3} \8212 You gain 2 life."
        tiered = "\8226 {0} \8212 Draw a card. \8226 {2} \8212 Draw two cards. \8226 {5} \8212 Draw three cards."
    Spec.assertEqWith s "spree" (priced spree) [([generic 1, generic 3], ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 2), 2)]
    Spec.assertEqWith s "tiered" (priced tiered) [([Just (ManaCost.MkManaCost []), generic 2, generic 5], ModeSelection.ChooseExactly 1, 3)]
    Foldable.for_ [spree, tiered] (inWording Scope.empty)

  -- The furthest place any words were looked for, whichever reading got there.
  Spec.it s "says where text with no reading stops" $ do
    Foldable.for_
      [ ("win a coin toss.", "win a coin toss."),
        ("when ~ enters, win a coin toss.", "win a coin toss."),
        ("destroy target creature with a hat.", "a hat."),
        ("{t}: draw a card. win a coin toss.", "win a coin toss."),
        ("choose one \8212 \8226 draw a card. \8226 win a coin toss.", "win a coin toss."),
        ("creatures you control have \"when ~ dies, win a coin toss.\"", "win a coin toss.\""),
        ("creatures you control have \"{t}: draw a card.\" win a coin toss.", " win a coin toss."),
        -- What is missing is the period.
        ("draw a card", "")
      ]
      (\(text, rest) -> Spec.assertEqWith s text (Ability.stopping Scope.empty (Text.pack text)) ([], Text.pack rest))
    -- Grammars small enough that nothing else looks at the same place.
    let stop g = Text.unpack . snd . Grammar.stopping g () . Text.pack
    Spec.assertEqWith s "a letter no choice opens with" (stop (Grammar.before "draw " (Grammar.choice [Grammar.word "a card", Grammar.word "two cards"])) "draw cards") "cards"
    Spec.assertEqWith s "words after a whole reading" (stop (Grammar.word "draw a card") "draw a card twice") " twice"

  Spec.it s "reads no card with something left unread" $ do
    let alone types text = Oracle.Face.bare (CardName.MkCardName (Text.pack "X")) (Just (Text.pack text)) Nothing Set.empty (TypeLine.MkTypeLine Set.empty (Set.fromList types) []) Nothing Nothing Map.empty
        refused types power text = either Foldable.toList (const []) (Reading.card Nothing (Layout.Normal, [(alone types text, fmap Text.pack power, Nothing)]))
    Spec.assertEqWith s "a passage not read" (refused [CardType.Instant] Nothing "Draw a card.\nWin a coin toss.") [Text.pack "not read: draw a card. >>>win a coin toss."]
    Spec.assertEqWith s "a loyalty the record lacks" (refused [CardType.Planeswalker] Nothing "") [Text.pack "type: loyalty or defense"]
    Spec.assertEqWith s "a passage a level qualifies" (refused [CardType.Creature] Nothing "LEVEL 1-4\n2/2\nWin a coin toss.") [Text.pack "not read: level 1-4\n2/2\n>>>win a coin toss."]
    Spec.assertEqWith s "a star nothing defines" (refused [CardType.Creature] (Just "*") "Flying") [Text.pack "power/toughness: a star no ability defines, or a number one does"]
    Spec.assertEqWith s "a spell's instructions on a permanent" (refused [CardType.Artifact] Nothing "Draw a card.") [Text.pack "text: an ability a card of its types does not have"]
    Spec.assertEqWith s "a static ability on a spell" (refused [CardType.Sorcery] Nothing "Creatures you control get +1/+1.") [Text.pack "text: an ability a card of its types does not have"]
    Spec.assertEqWith s "every passage not read" (refused [CardType.Creature] Nothing "Win a coin toss.\nFlying\nWhen X dies, win a coin toss.") [Text.pack "not read: >>>win a coin toss.", Text.pack "not read: when ~ dies, >>>win a coin toss."]
    let own = (alone [CardType.Creature] "Win a coin toss.", Nothing, Nothing)
        spell = (alone [CardType.Sorcery] "Lose a coin toss.", Nothing, Nothing)
    Spec.assertEqWith s "on every face" (either Foldable.toList (const []) (Reading.card Nothing (Layout.Adventure, [own, spell]))) [Text.pack "not read: >>>win a coin toss.", Text.pack "not read: >>>lose a coin toss."]
    let flying = Ability.Keywords [Keyword.Flying]
        haste = Ability.Keywords [Keyword.Haste]
    Spec.assertEqWith s "a passage read two ways" (Reading.one ((Text.pack "x", [flying, haste]), Text.empty)) (Left (Text.pack "read two ways: x"))
    Spec.assertEqWith s "one meaning read twice" (Reading.one ((Text.pack "x", [flying, flying]), Text.empty)) (Right flying)

-- | What is printed on a face, as 'Ingest.printed' gives it.
printed :: Face.Face Card.Card -> (Face.Face Card.Card, Maybe Text.Text, Maybe Text.Text)
printed face =
  let measured q = case q of
        Quantity.Literal n -> Text.pack (show n)
        Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal n) Quantity.Star)) -> Text.pack (show n <> "+*")
        _ -> Text.pack "*"
      -- A station card's is what its last symbol makes it (CR 722.2b).
      beside = Maybe.listToMaybe $ do
        Ability.Section (Section.Station _ (Just box)) _ <- Foldable.concatMap snd (Oracle.readings face)
        [box]
      power = Monad.mplus (fmap Power.unwrap (Face.power face)) (fmap fst beside)
      toughness = Monad.mplus (fmap Toughness.unwrap (Face.toughness face)) (fmap snd beside)
   in ((bare face) {Face.loyalty = Face.loyalty face, Face.defense = Face.defense face}, fmap measured power, fmap measured toughness)

-- | A face with none of its abilities, nor its power and toughness.
bare :: Face.Face Card.Card -> Face.Face Card.Card
bare face = (Oracle.Face.bare (Face.name face) (Face.oracleText face) (Face.manaCost face) (Face.colorIndicator face) (Face.typeLine face) Nothing Nothing Map.empty) {Face.vanguard = Face.vanguard face}

-- | What a face read in full does and its text does not say, given its scope.
unsaid :: Scope.Scope -> Face.Face Card.Card -> [(Text.Text, [Ability.Ability])] -> [Text.Text]
unsaid scope face passages =
  let whole = not (Foldable.null passages) && not (Foldable.any (Foldable.null . snd) passages)
      -- 'held' offers a defining ability in more ways than the text says.
      defining a = case a of
        Ability.Defining _ _ -> True
        _ -> False
      first = Foldable.concatMap (Foldable.concatMap spread . take 1 . snd) passages
      known = Set.fromList (Foldable.concatMap (fmap Meaning.said . Foldable.concatMap spread . snd) passages)
      lax = Foldable.concatMap (fmap Meaning.said . Foldable.concatMap spread . Ability.parse scope {Scope.lax = True} . fst) passages
      silent a = not (defining a || Foldable.elem a first || Set.member (Meaning.said a) known || Foldable.elem (Meaning.said a) lax)
      keywords = Set.fromList (Foldable.concatMap (\a -> case a of Ability.Keywords ks -> fmap Meaning.keyword ks; _ -> []) first)
      stated = foldMap (\a -> case a of Ability.Static x -> [x]; _ -> []) first
      parts = Set.fromList (Foldable.concatMap Meaning.partsOf stated)
      -- Whatever no passage could say.
      rest = Face.withRuleAbilities mempty face {Face.openingHandActions = mempty, Face.startingIntensity = Nothing, Face.minimumX = 0, Face.power = Nothing, Face.toughness = Nothing, Face.loyalty = Nothing, Face.canBeYourCommander = False, Face.deckRules = Set.empty, Face.defense = Nothing, Face.keywords = Map.empty, Face.spell = Face.defaultSpell, Face.modeCosts = Map.empty, Face.modeChooser = PlayerRelation.You, Face.enchant = [], Face.activatedAbilities = [], Face.triggeredAbilities = [], Face.replacementEffects = [], Face.playerAbilities = [], Face.deckLimit = Nothing, Face.banned = False, Face.staticAbilities = [], Face.counterability = Counterability.Counterable, Face.castingCosts = (Face.castingCosts face) {CastingCosts.additionalCosts = [], CastingCosts.additionalCostChoices = [], CastingCosts.optionalCosts = [], CastingCosts.costReductions = [], CastingCosts.alternativeCosts = []}, Face.castingRestrictions = [], Face.castingPermissions = [], Face.delayedAbilities = Map.differenceWith (\a b -> if a == b then Nothing else Just a) (Face.delayedAbilities face) (foldMap Casting.penalties (Face.castingPermissions face)), Face.characteristicPT = Nothing}
   in Monad.guard whole
        *> ( fmap (Text.pack . show) (filter silent (held face))
               <> fmap (Text.pack . show) (Set.toList (Set.difference (Set.map Meaning.keyword (Map.keysSet (Face.keywords face))) keywords))
               <> fmap (Text.pack . (\(family, p) -> family <> show p)) (Monad.guard (not (heldIn (ruledBy face) stated)) *> filter (\p -> Set.notMember p parts) (Meaning.partsOf (ruledBy face)))
               <> (Monad.guard (rest /= bare face) *> [Text.pack "a field no text says"])
           )

-- | The passages of a face, each with its readings, read as nothing the face
-- has, given its scope.
misread :: Scope.Scope -> Face.Face Card.Card -> [(Text.Text, [Ability.Ability])] -> [Text.Text]
misread scope face passages =
  let abilities = held face
      known = Set.fromList (fmap Meaning.said abilities)
      holds :: [Ability.Ability] -> Bool
      holds readings = Foldable.any (\reading -> Foldable.elem reading abilities) readings || Foldable.any (\reading -> Set.member (Meaning.said reading) known) readings
      keyworded a = case a of
        Ability.Keywords ks -> Foldable.all (\k -> Set.member (Meaning.keyword k) printedKeywords) ks
        -- A sentence may state part of what the data puts in one ability, or
        -- more than one of its abilities.
        Ability.Static x -> heldIn x [ruledBy face] || Foldable.all (\p -> Set.member p parts) (Meaning.partsOf x)
        _ -> False
      printedKeywords = Set.map Meaning.keyword (Map.keysSet (Face.keywords face))
      parts = Set.fromList (Meaning.partsOf (ruledBy face))
      -- Each ability a section comes to is one the face has.
      fits :: [Ability.Ability] -> Bool
      fits = Foldable.any (\reading -> let as = spread reading in not (Foldable.null as) && Foldable.all (\a -> keyworded a || holds [a]) as)
      agrees (passage, readings) = fits readings || fits (Ability.parse scope {Scope.lax = True} passage)
   in fmap fst (filter (\p -> not (Foldable.null (snd p)) && not (agrees p)) passages)

-- | Whether each change and rule is, as it is written, one of these, whose
-- 'Meaning.partsOf' then hold its own: a check that costs less.
heldIn :: Static.Statics -> [Static.Statics] -> Bool
heldIn x wholes =
  Foldable.all (\change -> Foldable.any (Foldable.elem change . Static.changes) wholes) (Static.changes x)
    && (Static.rules x == mempty || Foldable.any ((== Static.rules x) . Static.rules) wholes)

-- | What a reading comes to in card data ('Ability.spread').
spread :: Ability.Ability -> [Ability.Ability]
spread = Foldable.concat . Ability.spread

-- | A face's abilities of the kinds 'Ability.parse' reads, but for keywords.
held :: Face.Face Card.Card -> [Ability.Ability]
held face =
  (Monad.guard (Face.spell face /= Face.defaultSpell) *> [Ability.spelling face])
    <> fmap Ability.Enchant (Face.enchant face)
    <> fmap Ability.Activated (Face.activatedAbilities face)
    <> fmap Ability.Triggered (Face.triggeredAbilities face)
    <> fmap Ability.Entering (Face.replacementEffects face)
    <> fmap Ability.Rule (Face.playerAbilities face)
    <> (case Face.counterability face of Counterability.CantBeCountered c -> [Ability.Uncounterable c]; Counterability.Counterable -> [])
    <> fmap Ability.Additional (Oracle.additionalCosts face)
    <> fmap Ability.Costing (CastingCosts.costReductions (Face.castingCosts face))
    <> fmap Ability.Alternative (CastingCosts.alternativeCosts (Face.castingCosts face))
    <> (Monad.guard (not (Foldable.null (Face.castingRestrictions face))) *> [Ability.Restricted (Face.castingRestrictions face)])
    <> fmap Ability.Permitted (Face.castingPermissions face)
    <> (Monad.guard (Face.canBeYourCommander face) *> [Ability.Commanding])
    <> (Monad.guard (not (Foldable.null (Face.deckRules face))) *> [Ability.Building (Face.deckRules face)])
    <> fmap Ability.Limited (Foldable.toList (Face.deckLimit face))
    <> (Monad.guard (Face.banned face) *> [Ability.Banned])
    <> fmap Ability.Intense (Foldable.toList (Face.startingIntensity face))
    <> fmap Ability.Least (filter (> 0) [Face.minimumX face])
    <> fmap Ability.Opening (Face.openingHandActions face)
    <> foldMap (defined face) (Face.characteristicPT face)

-- | What a face says of permanents and lays down for them.
ruledBy :: Face.Face Card.Card -> Static.Statics
ruledBy face = Static.MkStatics {Static.changes = Face.staticAbilities face, Static.rules = Face.ruleAbilities face}

-- | What a characteristic-defining ability says of the numbers the face prints
-- as stars, for one of both or one of each.
defined :: Face.Face Card.Card -> CharacteristicPT.CharacteristicPT -> [Ability.Ability]
defined face pt =
  let starred measure star = case measure of
        Just Quantity.Star -> Just star
        Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n Quantity.Star))) -> Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n star)))
        -- "*+1" (Consuming Blob).
        Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus Quantity.Star n))) -> Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n star)))
        _ -> Nothing
      power = starred (fmap Power.unwrap (Face.power face)) (CharacteristicPT.power pt)
      toughness = starred (fmap Toughness.unwrap (Face.toughness face)) (CharacteristicPT.toughness pt)
   in [Ability.Defining power toughness, Ability.Defining power Nothing, Ability.Defining Nothing toughness]
