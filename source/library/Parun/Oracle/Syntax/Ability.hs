{-# LANGUAGE Safe #-}

-- Whole abilities as paragraphs of Oracle text (CR 113.3): what a spell does,
-- "[Cost]: [Effect.]", "When [event], [effect]", and what a symbol qualifies.
module Parun.Oracle.Syntax.Ability where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Causing as Causing
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Counters as Counters
import qualified Parun.Oracle.Syntax.Effect as Effect
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Licensing as Licensing
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Overload as Overload
import qualified Parun.Oracle.Syntax.Perpetual as Perpetual
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Section as Section
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

type Grammar = Reference.Grammar

-- | An ability of one of the kinds read here.
data Ability
  = -- | A line of keywords (CR 702.1).
    Keywords [Keyword.Keyword]
  | -- | What an Aura may be attached to (CR 303.4a).
    Enchant TargetSlot.TargetSlot
  | -- | What a spell does as it resolves (CR 113.3a).
    Spell (Modal.Modal Card.Card Effect.Ability)
  | -- | The same of a spell each of whose modes has a cost of its own (CR 700.2h).
    Priced [Cost.Type.Cost Keyword.Keyword] (Modal.Modal Card.Card Effect.Ability)
  | -- | The same where an opponent chooses the mode (CR 700.2e).
    Conceded (Modal.Modal Card.Card Effect.Ability)
  | -- | CR 113.3b.
    Activated (ActivatedAbility.ActivatedAbility Card.Card Effect.Ability)
  | -- | CR 113.3c.
    Triggered (TriggeredAbility.TriggeredAbility Card.Card Effect.Ability)
  | -- | A static ability that changes permanents or restricts them (CR 113.3d).
    Static Static.Statics
  | -- | How the source enters (CR 614.1d).
    Entering Static.Replacement
  | -- | The replacement effects one sentence states (CR 614.1a, CR 615.1).
    Replacing [Static.Replacement]
  | -- | The power and toughness it says the source has (CR 604.3).
    Defining (Maybe Quantity.Quantity) (Maybe Quantity.Quantity)
  | -- | A rule for players (CR 604.1).
    Rule PlayerStaticAbility.PlayerStaticAbility
  | -- | It can't be countered, while the condition holds (CR 113.6g).
    Uncounterable (Maybe Condition.Type.Condition)
  | -- | What casting it costs besides its mana cost (CR 118.8).
    Additional Cost.Additional
  | -- | What changes its own cost (CR 601.2f).
    Costing CostReduction.CostReduction
  | -- | What it may be cast for rather than its mana cost (CR 118.9).
    Alternative AlternativeCost.AlternativeCost
  | -- | When alone it may be cast (CR 601.3).
    Restricted [CastingRestriction.CastingRestriction]
  | -- | From where or when else it may be cast (CR 601.3).
    Permitted CastingPermission.CastingPermission
  | -- | It can be your commander (CR 903.3a).
    Commanding
  | -- | What a deck it is the commander of may hold (CR 903.5e).
    Building (Set.Set DeckRule.DeckRule)
  | -- | How many of it a deck may hold (CR 100.2a).
    Limited DeckLimit.DeckLimit
  | -- | It is banned (CR 113.6n).
    Banned
  | -- | The intensity Alchemy has it start with.
    Intense Natural.Natural
  | -- | The least its X may be (CR 107.3a).
    Least Natural.Natural
  | -- | What it lets you do with it from your opening hand (CR 103.6).
    Opening (HandAction.HandAction Card.Card)
  | -- | Several, which one passage says.
    Joined [Ability]
  | -- | A symbol and the abilities it qualifies, as printed.
    Section Section.Symbol [Ability]
  deriving (Eq, Ord, Show)

-- | What an ability comes to in card data: itself, two rules apart, or for a
-- section those its symbol makes of the ones it qualifies, if it can qualify
-- them all.
spread :: Ability -> Maybe [Ability]
spread a = case a of
  Replacing rs -> Just (fmap Entering rs)
  Section symbol within ->
    let gated make = foldMap make (Section.gate symbol)
        -- What the source has while the symbol says so, or an ability apart.
        qualified x = case x of
          Keywords ks -> Just (fmap Modification.GainKeyword ks, [])
          Activated y
            | symbol == Section.Solved -> Just ([], gated (\c -> [Activated y {ActivatedAbility.restrictions = ActivationRestriction.OnlyIf c : ActivatedAbility.restrictions y}]))
            | symbol == Section.MaxSpeed -> Just ([], gated (\c -> [Activated y {ActivatedAbility.condition = Just c}]))
            | otherwise -> Just ([Modification.GainAbility (GrantedAbility.Activated y)], [])
          Triggered y
            | symbol == Section.Solved -> Just ([], gated (\c -> [Triggered y {TriggeredAbility.intervening = Just (Section.also c (TriggeredAbility.intervening y))}]))
            | otherwise -> Just ([Modification.GainAbility (GrantedAbility.Triggered y)], [])
          -- Refused: no card says both when it holds and max speed.
          Static y | symbol == Section.MaxSpeed, Foldable.any (Maybe.isJust . StaticAbility.condition) (Static.changes y) -> Nothing
          Static y ->
            Just
              ( if Static.rules y == mempty then [] else [Modification.GainAbility (GrantedAbility.Rules (Static.rules y))],
                gated (\c -> Monad.guard (not (Foldable.null (Static.changes y))) *> [Static mempty {Static.changes = fmap (\z -> z {StaticAbility.condition = Just (Section.also c (StaticAbility.condition z))}) (Static.changes y)}])
              )
          Entering y -> Just ([], gated (\c -> [Entering y {PrintedReplacement.condition = Just (Section.also c (PrintedReplacement.condition y))}]))
          Joined ys -> fmap mconcat (traverse qualified ys)
          Replacing ys -> Just ([], gated (\c -> fmap (\y -> Entering y {PrintedReplacement.condition = Just (Section.also c (PrintedReplacement.condition y))}) ys))
          Rule y -> Just ([], gated (\c -> [Rule y {PlayerStaticAbility.condition = Just (Section.also c (PlayerStaticAbility.condition y))}]))
          _ -> Nothing
        having ms = case NonEmpty.nonEmpty ms of
          Just some -> gated (\c -> [Static mempty {Static.changes = [StaticAbility.MkStaticAbility {StaticAbility.affected = Section.source, StaticAbility.condition = Just c, StaticAbility.functionsFrom = Set.empty, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing, StaticAbility.characteristicDefining = False, StaticAbility.modifications = some}]}])
          Nothing -> []
        alone = do
          (gained, apart) <- fmap mconcat (traverse qualified within)
          Just (having (Section.boxed symbol <> gained) <> apart)
        designating effect = Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [Mode.MkMode {Mode.clauses = Seq.singleton (Sentence.clause Optionality.Mandatory Nothing [effect]), Mode.targetSlots = Map.empty}]
     in case symbol of
          Section.Bar cost n ->
            let named = Keyword.ClassLevel (Section.level n)
                gaining = (Quotation.costing cost (designating (Effect.Type.SetClassLevel (SetClassLevel.MkSetClassLevel {SetClassLevel.level = Section.level n, SetClassLevel.slot = Target.selfSlot})))) {ActivatedAbility.keyword = Just named}
             in fmap ([Keywords [named], Activated gaining] <>) alone
          Section.Solving c -> case within of
            [] ->
              Just
                [ Triggered
                    (Quotation.triggering (TriggerCondition.StepBegins StepBegins.MkStepBegins {StepBegins.phase = Phase.Ending EndingStep.EndStep, StepBegins.ordinal = Nothing, StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)}) (designating (Effect.Type.Designate Designate.MkDesignate {Designate.designation = Designation.Solved, Designate.slot = Target.selfSlot, Designate.value = Nothing})))
                      { TriggeredAbility.intervening = Just (Section.also c (Just (Comparing.compares (Quantity.HasDesignation Designation.Solved) Comparison.Exactly 0)))
                      }
                ]
            _ -> Nothing
          Section.Keyworded k ->
            let stamped x = case x of
                  Activated y -> Activated y {ActivatedAbility.keyword = Just k}
                  _ -> x
                -- A card in a hand is what has forecast (CR 702.57a), where no
                -- card data asks for it.
                named = Monad.guard (k /= Keyword.Forecast) *> [Keywords [k]]
             in fmap ((named <>) . fmap stamped . Foldable.concat) (traverse spread within)
          _ -> case (Section.events symbol, within) of
            (Nothing, _) -> alone
            (Just on, [Spell m]) -> Just (fmap (\e -> Triggered (Quotation.triggering e m)) on)
            _ -> Nothing
  Joined as -> fmap Foldable.concat (traverse spread as)
  _ -> Just [a]

-- | What an ability its own passage names is called, the name meaning nothing.
itself :: AbilityName.AbilityName
itself = AbilityName.MkAbilityName (Text.pack "ability")

-- | An activated ability and what changes its cost, with its name changed.
renamed :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> Ability -> Ability
renamed name a = case a of
  Activated x -> Activated x {ActivatedAbility.name = fmap name (ActivatedAbility.name x)}
  Rule r
    | PlayerEffect.ModifyCost m <- PlayerStaticAbility.effect r,
      CostSubject.Activations c <- CostModifier.subject m ->
        Rule r {PlayerStaticAbility.effect = PlayerEffect.ModifyCost m {CostModifier.subject = CostSubject.Activations c {ActivationCriteria.whichAbility = fmap name (ActivationCriteria.whichAbility c)}}}
  Joined as -> Joined (fmap (renamed name) as)
  _ -> a

-- | An ability with the box given beside each station symbol it opens with.
boxedBy :: (Section.Symbol -> Maybe Section.Box) -> Ability -> Ability
boxedBy box a = case a of
  Section symbol@(Section.Station n _) within -> Section (Section.Station n (box symbol)) within
  _ -> a

-- | An ability, or a symbol and those it qualifies.
ability :: Grammar Ability
ability = Grammar.choice [unqualified, section]

-- | A symbol and the abilities it qualifies, each a paragraph.
section :: Grammar Ability
section =
  let paragraphs = Grammar.separated (Grammar.word "\n") unqualified
      after symbol = case symbol of
        Section.Level {} -> Grammar.choice [Grammar.before "\n" paragraphs, Grammar.exactly "" []]
        Section.Station {} -> paragraphs
        Section.Bar {} -> Grammar.before "\n" paragraphs
        Section.Solving _ -> Grammar.exactly "" []
        Section.Solved -> Grammar.only unqualified
        Section.MaxSpeed -> Grammar.only unqualified
        Section.Keyworded _ -> Grammar.only activated
        -- What befell is a counter put on the source (CR 715.2b).
        Section.Chapters _ -> triggered [Target.selfSlot]
        Section.Visit -> triggered []
      -- What a triggered ability of a permanent does, in whose cost no X is
      -- announced.
      triggered befallen =
        let entered s = s {Scope.permanent = True, Scope.announced = False, Scope.befallen = befallen}
            g = Effect.modal
         in Grammar.only (Grammar.embed Spell (\a -> case a of Spell m -> Just m; _ -> Nothing) g {Grammar.parse = Grammar.parse g . entered, Grammar.render = Grammar.render g . entered})
   in Grammar.admitting (const (Maybe.isJust . spread)) $
        Grammar.depending
          Section.symbol
          (\a -> case a of Section symbol _ -> [symbol]; _ -> [])
          (\symbol -> Grammar.partial (Just . Section symbol) (\a -> case a of Section _ within -> Just within; _ -> Nothing) (after symbol))

-- | An ability no symbol qualifies.
unqualified :: Grammar Ability
unqualified =
  Grammar.choice
    [ Grammar.embed Keywords (\a -> case a of Keywords ks -> Just ks; _ -> Nothing) Syntax.Keyword.line,
      Grammar.embed Keywords (\a -> case a of Keywords ks -> Just ks; _ -> Nothing) (Grammar.before (Reference.self <> " has ") (Grammar.after (Grammar.only Syntax.Keyword.reckoned) ".")),
      -- Fruitcake Elemental's, which no Oracle text says.
      Scope.rarely (Grammar.exactly (Reference.self <> " is indestructible.") (Keywords [Keyword.Indestructible])),
      -- CR 701.43d.
      Grammar.exactly ("You may exert " <> Reference.self <> " as it attacks.") (Keywords [Keyword.Exert Exert.plain]),
      Grammar.embed Enchant (\a -> case a of Enchant t -> Just t; _ -> Nothing) (Grammar.before "Enchant " Reference.enchantable),
      Grammar.embed Triggered (\a -> case a of Triggered t -> Just t; _ -> Nothing) (Quotation.triggered Effect.modal),
      Grammar.exactly "Double team" (Triggered Perpetual.doubleTeam),
      activated,
      equipping,
      flashing,
      awakening,
      own (\a -> case a of Static x -> Just x; _ -> Nothing) Static Effect.statics,
      own (\a -> case a of Static x -> Just x; _ -> Nothing) Static (Static.heading Effect.statics),
      Grammar.embed Static (\a -> case a of Static x -> Just x; _ -> Nothing) (Static.headed (Quotation.triggered Effect.modal)),
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering (Static.entering Effect.quotation),
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering Static.arrivals,
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering PhraseBook.replacements,
      own (\a -> case a of Static (Static.MkStatics [x] rules) | rules == mempty -> Just x; _ -> Nothing) (\x -> Static (Static.MkStatics [x] mempty)) PhraseBook.standings,
      -- "As ~ enters, choose a permanent. When the chosen permanent ..." (CR 607.2d).
      Grammar.mentioning ". when the chosen " $
        Grammar.embed
          (\(r, t) -> Joined [Entering r, Triggered t])
          (\a -> case a of Joined [Entering r, Triggered t] -> Just (r, t); _ -> Nothing)
          (Grammar.both (Trigger.speaking (Grammar.after (Static.entering Effect.quotation) ". ")) (Quotation.triggered Effect.modal)),
      own (\a -> case a of Entering r -> Just r; _ -> Nothing) Entering emblazoned,
      own (\a -> case a of Replacing rs -> Just rs; _ -> Nothing) Replacing (Grammar.choice [Static.enteringTapped, Static.enteringTwice, Static.escaping, Static.graded]),
      -- "When it enters this way", which was so as it entered.
      Grammar.mentioning ". when it enters this way, " $
        Grammar.partial
          (\(r, m) -> Monad.guard (PrintedReplacement.condition r == Just Static.escaped) *> Just (Joined [Entering r, Triggered (escapedly m)]))
          (\a -> case a of Joined [Entering r, Triggered t] | t == escapedly (TriggeredAbility.modal t) -> Just (r, TriggeredAbility.modal t); _ -> Nothing)
          (Trigger.speaking (Grammar.both (Grammar.after (Static.entering Effect.quotation) ". When it enters this way, ") Effect.modal)),
      own (\a -> case a of Joined [Entering r, Static x] -> Just (r, x); _ -> Nothing) (\(r, x) -> Joined [Entering r, Static x]) Static.stayingTapped,
      own (\a -> case a of Replacing rs -> Just rs; _ -> Nothing) Replacing (Replacement.replacing Effect.instructing),
      -- "Prevent that damage. When damage is prevented this way, ..." (CR 615.13).
      Grammar.mentioning ". when damage is prevented this way, " $
        Grammar.partial
          (\(rs, (c, m)) -> let t = Quotation.triggering c m in Monad.guard (prevents rs t) *> Just (Joined [Replacing rs, Triggered t]))
          (\a -> case a of Joined [Replacing rs, Triggered t] | prevents rs t, t == Quotation.triggering (TriggeredAbility.condition t) (TriggeredAbility.modal t) -> Just (rs, (TriggeredAbility.condition t, TriggeredAbility.modal t)); _ -> Nothing)
          (Trigger.speaking (Grammar.both (Grammar.after (Replacement.replacing Effect.instructing) ". ") (Grammar.both (Grammar.after Trigger.prevented ", ") Effect.modal))),
      own (\a -> case a of Defining p t -> Just (p, t); _ -> Nothing) (uncurry Defining) Static.characteristic,
      own (\a -> case a of Rule r -> Just r; _ -> Nothing) Rule (Grammar.choice [Static.governing, Replacement.unpreventable]),
      own (\a -> case a of Joined as | Just (rs, Static x) <- List.unsnoc as -> fmap (\ys -> (ys, x)) (traverse (\r -> case r of Rule y -> Just y; _ -> Nothing) rs); _ -> Nothing) (\(rs, x) -> Joined (fmap Rule rs <> [Static x])) Static.jointly,
      own ruled ruling Static.unchanging,
      own ruled ruling Static.truce,
      own ruled ruling Casting.rules,
      own ruled ruling Causing.rules,
      own (\a -> case a of Joined as | Just (rs, Static x) <- List.unsnoc as -> fmap (\ys -> (ys, x)) (traverse (\r -> case r of Rule y -> Just y; _ -> Nothing) rs); _ -> Nothing) (\(rs, x) -> Joined (fmap Rule rs <> [Static x])) (Licensing.changing Effect.quotation),
      Grammar.embed (\(rs, t) -> Joined (fmap Rule rs <> [Triggered t])) (\a -> case a of Joined as | Just (rs, Triggered t) <- List.unsnoc as -> fmap (\ys -> (ys, t)) (traverse (\r -> case r of Rule y -> Just y; _ -> Nothing) rs); _ -> Nothing) (Trigger.speaking (Licensing.triggering Effect.modal)),
      Grammar.exactly (Reference.self <> " can't be countered.") (Uncounterable Nothing),
      Grammar.exactly (Reference.self <> " can be your commander.") Commanding,
      -- The Unknown Event's keyword for it on a sorcery.
      Grammar.exactly "Spell commander" Commanding,
      Grammar.exactly (Reference.self <> " is banned.") Banned,
      Grammar.embed Building (\a -> case a of Building rs -> Just rs; _ -> Nothing) building,
      Grammar.embed
        Limited
        (\a -> case a of Limited n -> Just n; _ -> Nothing)
        ( Grammar.before "A deck can have " $
            Grammar.after
              ( Grammar.choice
                  [ Grammar.exactly "any number of" DeckLimit.AnyNumber,
                    Grammar.embed (DeckLimit.UpTo . Integer.toNaturalSaturating) (\n -> case n of DeckLimit.UpTo most -> Just (toInteger most); _ -> Nothing) (Grammar.before "up to " Number.several)
                  ]
              )
              (" cards named " <> Reference.self <> ".")
        ),
      Grammar.embed (Intense . Integer.toNaturalSaturating) (\a -> case a of Intense n -> Just (toInteger n); _ -> Nothing) (Grammar.before "Starting intensity " Grammar.digits),
      Grammar.exactly "X can't be 0." (Least 1),
      Grammar.embed Opening (\a -> case a of Opening h -> Just h; _ -> Nothing) handAction,
      Grammar.embed Additional (\a -> case a of Additional c -> Just c; _ -> Nothing) (Grammar.after (Reference.supposing (\s -> s {Scope.known = Scope.Announced}) Cost.additional) "."),
      -- "... sacrifice any number of creatures. ~ costs {2} less to cast for each
      -- creature sacrificed this way."
      Grammar.embed
        (\(c, r) -> Joined [Additional c, Costing r])
        (\a -> case a of Joined [Additional c, Costing r] -> Just (c, r); _ -> Nothing)
        (Grammar.both (Grammar.after (Reference.noting (\c -> case c of Cost.Paid cs -> Cost.numbered_ cs . Cost.removals cs; _ -> id) (Grammar.admitting (\_ c -> case c of Cost.Paid _ -> True; _ -> False) Cost.additional)) ". ") (Grammar.after Pricing.own ".")),
      Grammar.embed Costing (\a -> case a of Costing r -> Just r; _ -> Nothing) (Grammar.after Pricing.own "."),
      own (\a -> case a of Alternative c -> Just c; _ -> Nothing) Alternative Casting.alternative,
      own (\a -> case a of Restricted rs -> Just rs; _ -> Nothing) Restricted Casting.restricted,
      own (\a -> case a of Permitted p -> Just p; _ -> Nothing) Permitted Casting.permitted,
      Grammar.exactly ("you may cast " <> Reference.self <> " from your graveyard, but not from anywhere else.") (Joined [Restricted [CastingRestriction.OnlyFrom Zone.Graveyard], Permitted (CastingPermission.CastFrom (ZonePermission.plain Zone.Graveyard))]),
      Grammar.exactly ("you may cast " <> Reference.self <> " from your graveyard or from exile.") (Joined (fmap (Permitted . CastingPermission.CastFrom . ZonePermission.plain) [Zone.Graveyard, Zone.Exile])),
      -- "At end of combat, ..." on a permanent is a trigger of its own, not a
      -- spell's delayed one (CR 113.3a).
      Grammar.embed Spell (\a -> case a of Spell m -> Just m; _ -> Nothing) (Grammar.admitting (\s m -> Set.disjoint permanents (Scope.kinds s) || not (delays m)) (Overload.overloading Effect.modal)),
      -- "For each number between 1 and X, ... . X can't be 0."
      Grammar.embed
        (\m -> Joined [Spell m, Least 1])
        (\a -> case a of Joined [Spell m, Least 1] -> Just m; _ -> Nothing)
        (Grammar.closed (Grammar.admitting (\s _ -> Set.disjoint permanents (Scope.kinds s)) Effect.modal) " X can't be 0."),
      Grammar.embed Conceded (\a -> case a of Conceded m -> Just m; _ -> Nothing) Effect.conceded,
      Grammar.embed (uncurry Priced) (\a -> case a of Priced costs m -> Just (costs, m); _ -> Nothing) Effect.priced
    ]

-- | "As ~ enters, you get an emblem with ..." (CR 114.1, CR 614.1c).
emblazoned :: Grammar Static.Replacement
emblazoned =
  let given c = EntryRewrite.RunEffects EntryRun.AsEnters (Seq.singleton (Effect.Type.CreateEmblem CreateEmblem.MkCreateEmblem {CreateEmblem.card = c, CreateEmblem.player = PlayerRef.Relative PlayerRelation.You}))
      make c = PrintedReplacement.MkPrintedReplacement {PrintedReplacement.condition = Nothing, PrintedReplacement.effect = ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (given c)), PrintedReplacement.functionsFrom = Set.empty, PrintedReplacement.name = Nothing}
      match r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e | EntryRewrite.RunEffects _ es <- EntryR.rewrite e, [Effect.Type.CreateEmblem c] <- Foldable.toList es -> Just (CreateEmblem.card c)
        _ -> Nothing
   in Grammar.embed make match (Grammar.before ("As " <> Reference.self <> " enters, you get ") (Token.emblem Effect.quotation))

-- | Whether the first prevents damage and does no more, and the other watches for
-- that.
prevents :: [Static.Replacement] -> TriggeredAbility.TriggeredAbility Card.Card Effect.Ability -> Bool
prevents rs t =
  let bare r = case PrintedReplacement.effect r of
        ReplacementEffect.DamageR d -> DamageR.rewrite d == DamageRewrite.PreventAll && Foldable.null (DamageR.riders d)
        _ -> False
      watches c = case c of
        TriggerCondition.SelfPreventsDamage _ -> True
        _ -> False
   in Foldable.all bare rs && watches (TriggeredAbility.condition t)

-- | "A deck with this commander can have Angel cards of any color identity and any
-- basic land cards."
building :: Grammar (Set.Set DeckRule.DeckRule)
building =
  let basic = Filter.And [Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic), Filter.HasCardType CardType.Land]
      lands = Foldable.elem (Filter.HasCardType CardType.Land) . Noun.conjuncts
      cards = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      exempt =
        Grammar.choice
          [ Grammar.admitting (const lands) (Grammar.before "any " cards),
            Grammar.admitting (const (not . lands)) (Grammar.after cards " of any color identity")
          ]
      exemptions =
        Grammar.partial
          (Just . Set.fromList . fmap DeckRule.AnyColorIdentity)
          (fmap (List.sortOn (== basic)) . traverse (\r -> case r of DeckRule.AnyColorIdentity f -> Just f; _ -> Nothing) . Set.toList)
          (Grammar.listed "and" exempt)
      extra =
        Grammar.partial
          (\f -> Just (Set.fromList [DeckRule.ChosenExtraColor f, DeckRule.AnyColorIdentity basic]))
          (\rs -> case filter (/= DeckRule.AnyColorIdentity basic) (Set.toList rs) of [DeckRule.ChosenExtraColor f] | Set.size rs == 2 -> Just f; _ -> Nothing)
          (Grammar.before ("if " <> Reference.self <> " is your commander, the color identity of ") (Grammar.after cards " in your deck can include one color of your choice not in your commander's color identity, and your deck can have any basic land cards."))
   in Grammar.choice
        [ Grammar.exactly "a deck with this commander has no maximum deck size." (Set.singleton DeckRule.NoMaximumDeckSize),
          Grammar.before "a deck with this commander can have " (Grammar.after exemptions "."),
          extra
        ]

-- | What a face's spell does, with the costs of its modes where each has one, or
-- that an opponent chooses among them.
spelling :: Face.Face Card.Card -> Ability
spelling f =
  let costs = Face.modeCosts f
      every = fmap ModeIndex.MkModeIndex (List.genericTake (Foldable.length (Modal.modes (Face.spell f))) [0 ..])
      whole = if Face.modeChooser f == PlayerRelation.Opponent then Conceded (Face.spell f) else Spell (Face.spell f)
   in if Map.null costs || Map.keys costs /= every then whole else Priced (Map.elems costs) (Face.spell f)

-- | "If ~ is in your opening hand, you may begin the game with it on the
-- battlefield" (CR 103.6a), and "you may reveal ~ from your opening hand. If you
-- do, ..." (CR 103.6b).
handAction :: Grammar (HandAction.HandAction Card.Card)
handAction =
  let action = HandAction.MkHandAction Nothing
      beginning = action [Move.moving Zone.Battlefield Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot Target.selfSlot)]
      reveal = Effect.Type.Reveal Reveal.MkReveal {Reveal.ref = ObjectRef.InSlot Target.selfSlot, Reveal.slot = Nothing, Reveal.revealer = Nothing}
      -- No target is chosen: the action is no spell or ability.
      told m = do
        [x] <- Just (Foldable.toList (Modal.modes m))
        let es = Foldable.toList (Mode.allEffects x)
        Monad.guard (m == Reflexive.taking es)
        Just (action (reveal : es))
      match h = case HandAction.effects h of
        e : es | e == reveal, h == action (e : es) -> Just (Reflexive.taking es)
        _ -> Nothing
      opening g = g {Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, after {Scope.opening = False}, rest)) (Grammar.parse g s {Scope.opening = True} t), Grammar.render = \s a -> fmap (fmap (\after -> after {Scope.opening = False})) (Grammar.render g s {Scope.opening = True} a)}
   in Grammar.choice
        [ Grammar.exactly ("If " <> Reference.self <> " is in your opening hand, you may begin the game with it on the battlefield.") beginning,
          Grammar.partial told match (Grammar.before ("You may reveal " <> Reference.self <> " from your opening hand. If you do, ") (opening Effect.modal)),
          Grammar.after PhraseBook.openings "."
        ]

-- | Whether a spell does no more than set up a delayed trigger.
delays :: Modal.Modal Card.Card Effect.Ability -> Bool
delays m = case foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m) of
  [Effect.Type.ArmDelayedTrigger _] -> True
  _ -> False

-- | The card types whose text is no spell's.
permanents :: Set.Set (Filter.Filter Keyword.Keyword)
permanents = Set.fromList (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])

-- | An activated ability, and what it says changes its cost.
activated :: Grammar Ability
activated =
  let make (a, change) = case change of
        Nothing -> Activated a
        Just r -> Joined [Activated a {ActivatedAbility.name = Just itself}, Rule r]
      match x = case x of
        Activated a -> Just (a, Nothing)
        Joined [Activated a, Rule r] -> Just (a {ActivatedAbility.name = Nothing}, Just r)
        _ -> Nothing
      pricing = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Pricing.activation (Pricing.named itself))]
   in Grammar.embed make match (Chance.interrupted (Quotation.activatedBeside pricing Effect.activated))

-- | "Equip {4}. This ability costs {3} less to activate if you're the monarch",
-- and likewise of specialize.
equipping :: Grammar Ability
equipping =
  let equips k = case k of
        Keyword.Equip _ -> True
        Keyword.Specialize _ -> True
        _ -> False
   in Grammar.depending
        (Grammar.after (Grammar.admitting (const equips) Syntax.Keyword.keyword) ".")
        (\a -> case a of Joined [Keywords [k], Rule _] -> [k]; _ -> [])
        (\k -> Grammar.embed (\r -> Joined [Keywords [k], Rule r]) (\a -> case a of Joined [_, Rule r] -> Just r; _ -> Nothing) (Pricing.activation (Pricing.given k)))

-- | "Flashback {8}{W}{W}. ~ costs {X} less to cast this way, where X is …" (CR
-- 702.34a, CR 601.2f).
flashing :: Grammar Ability
flashing =
  let flashes k = case k of
        Keyword.Flashback _ -> True
        _ -> False
      cheaper k q =
        CostReduction.MkCostReduction
          { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic 1],
            CostReduction.components = [],
            CostReduction.perEach = q,
            CostReduction.condition = Just (Comparing.least 1 (Quantity.CastUsing (KeywordDesignator.OfKeyword k))),
            CostReduction.whichTargets = Nothing,
            CostReduction.noneTargeted = False,
            CostReduction.direction = CostDirection.Less
          }
   in Grammar.depending
        (Grammar.after (Grammar.admitting (const flashes) Syntax.Keyword.keyword) ".")
        (\a -> case a of Joined [Keywords [k], Costing _] -> [k]; _ -> [])
        ( \k ->
            Grammar.embed
              (\q -> Joined [Keywords [k], Costing (cheaper k q)])
              (\a -> case a of Joined [_, Costing r] | r == cheaper k (CostReduction.perEach r) -> Just (CostReduction.perEach r); _ -> Nothing)
              (Grammar.before (" " <> Reference.self <> " costs {X} less to cast this way, where X is ") (Grammar.after Count.amount "."))
        )

-- | A spell's instructions, then "awaken 4\8212{5}{U}", which adds to them where
-- its cost was paid, a target of its own with it (CR 702.113a).
awakening :: Grammar Ability
awakening =
  let land = SlotName.MkSlotName (Text.pack "land")
      yours = Filter.And [Filter.HasCardType CardType.Land, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
      changed m = Effect.Type.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.InSlot land, ModifyTarget.each = Nothing}
      awoken n =
        ( Sentence.clause Optionality.Mandatory Nothing $
            Counters.growing (Quantity.Literal n) land
              : fmap
                changed
                [ Modification.CardType ChangeMode.InAddition CardType.Creature,
                  Modification.CreatureSubtype ChangeMode.InAddition (Subtype.Listed ListedSubtype.Elemental),
                  Modification.SetBasePowerToughness SetBasePowerToughness.MkSetBasePowerToughness {SetBasePowerToughness.power = Just (Quantity.Literal 0), SetBasePowerToughness.toughness = Just (Quantity.Literal 0)},
                  Modification.GainKeyword Keyword.Haste
                ]
        )
          { Clause.condition = Just (Comparing.least 1 (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Awaken)))
          }
      make (m, (n, c)) = case Foldable.toList (Modal.modes m) of
        [mode] -> Just (Joined [Keywords [Keyword.Awaken c], Spell m {Modal.modes = Seq.singleton mode {Mode.clauses = Mode.clauses mode Seq.|> awoken n, Mode.targetSlots = Map.insert land (TargetSlot.required Pool.Permanents (Just yours)) (Mode.targetSlots mode)}}])
        _ -> Nothing
      match a = case a of
        Joined [Keywords [Keyword.Awaken c], Spell m]
          | [mode] <- Foldable.toList (Modal.modes m),
            before Seq.:|> clause <- Mode.clauses mode,
            Effect.Type.PutCounters p : _ <- Foldable.toList (Clause.effects clause),
            Quantity.Literal n <- PutCounters.quantity p ->
              Just (m {Modal.modes = Seq.singleton mode {Mode.clauses = before, Mode.targetSlots = Map.delete land (Mode.targetSlots mode)}}, (n, c))
        _ -> Nothing
   in Grammar.mentioning " awaken " $
        Grammar.partial make match (Grammar.both Effect.modal (Grammar.before " Awaken " (Grammar.both (Grammar.after Grammar.digits "\8212") Cost.cost)))

-- | What a permanent that escaped does as it enters.
escapedly :: Modal.Modal Card.Card Effect.Ability -> TriggeredAbility.TriggeredAbility Card.Card Effect.Ability
escapedly m = (Quotation.triggering (TriggerCondition.Enters EntersTrigger.defaultValue) m) {TriggeredAbility.intervening = Just Static.escaped, TriggeredAbility.checked = InterveningCheck.OnTriggerOnly}

-- | One rule for players or several, and back.
ruling :: [PlayerStaticAbility.PlayerStaticAbility] -> Ability
ruling rs = case rs of
  [r] -> Rule r
  _ -> Joined (fmap Rule rs)

ruled :: Ability -> Maybe [PlayerStaticAbility.PlayerStaticAbility]
ruled a = case a of
  Rule r -> Just [r]
  Joined as -> traverse (\x -> case x of Rule r -> Just r; _ -> Nothing) as
  _ -> Nothing

-- | A sentence that is a permanent's ability by itself.
own :: (Ability -> Maybe a) -> (a -> Ability) -> Grammar a -> Grammar Ability
own match make g = Grammar.partial (Just . make) match (Trigger.speaking (Grammar.after g "."))

-- | A scope whose descriptions can say numbers.
numerate :: Scope.Scope -> Scope.Scope
numerate s = s {Scope.amounts = Scope.MkAmounts Count.amount}

-- | Every reading of one ability's text, the preferred first: the text in lower
-- case with the card naming itself "~", as 'Parun.Oracle.Normalise.selfReferences'
-- leaves it and reminder text gone.
parse :: Scope.Scope -> Text.Text -> [Ability]
parse scope = fst . stopping scope

-- | 'parse', and what is left of the text where it stops if it has no reading.
stopping :: Scope.Scope -> Text.Text -> ([Ability], Text.Text)
stopping scope = Bifunctor.first (ListUtils.nubOrd . fmap fst . filter (Maybe.isNothing . Scope.demanded . snd)) . Grammar.stopping ability (numerate scope)

-- | What a passage says as a line of keywords alone.
keywords :: Text.Text -> [[Keyword.Keyword]]
keywords = fmap fst . Grammar.readings Syntax.Keyword.line Scope.empty

-- | Every wording of an ability in the scope given, the preferred first, with
-- the card naming itself as given.
render :: Text.Text -> Scope.Scope -> Ability -> [Text.Text]
render name = wordings (Text.replace (Text.pack Reference.granter) name . Text.replace (Text.pack Reference.self) name)

-- | 'render', given what becomes of the symbols for the card's name. A wording
-- with an X it never says the value of is none.
wordings :: (Text.Text -> Text.Text) -> Scope.Scope -> Ability -> [Text.Text]
wordings named scope a = ListUtils.nubOrd (fmap (sentences . Quotation.punctuated . named . fst) (filter (Maybe.isNothing . Scope.defined . snd) (Grammar.render ability (numerate scope) a)))

-- | Wordings in the scope given, those whose every clause the text in lower case
-- holds straight after the first few, so that one of its own is not looked for
-- among them all.
nearest :: Text.Text -> (Scope.Scope -> [Text.Text]) -> Scope.Scope -> [Text.Text]
nearest text worded scope =
  let (first, others) = splitAt 8 (worded scope)
      near = Monad.guard (not (Foldable.null others)) *> worded scope {Scope.aimed = Just text}
   in ListUtils.nubOrd (first <> near <> others)

-- | The text with each paragraph, sentence, a cost's effect, a quotation and
-- what a symbol qualifies opening in upper case.
sentences :: Text.Text -> Text.Text
sentences =
  let go start quoting s = case s of
        [] -> []
        '"' : rest -> '"' : go (not quoting) (not quoting) rest
        ' ' : '\'' : rest | quoting -> ' ' : '\'' : go True quoting rest
        '\n' : rest -> '\n' : go True False rest
        c : rest
          | start && Char.isAlpha c -> Char.toUpper c : go False quoting rest
          | Foldable.elem c (".:\8226|\8212" :: String) -> c : opened quoting rest
          | Char.isSpace c -> c : go start quoting rest
          | otherwise -> c : go False quoting rest
      opened quoting s = case s of
        ' ' : rest -> ' ' : go True quoting rest
        -- Nor does a quotation inside one end it.
        '\'' : '"' : rest | quoting -> '\'' : '"' : opened False rest
        -- The period of a sentence ending in a quotation is inside it.
        '"' : rest | quoting -> '"' : opened False rest
        _ -> go False quoting s
   in Text.pack . go True False . Text.unpack
