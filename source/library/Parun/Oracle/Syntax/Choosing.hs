{-# LANGUAGE Safe #-}

-- Qualities chosen as a spell or ability resolves (CR 608.2d): "choose a color",
-- "choose a creature type", after which "that color" is the one chosen.
module Parun.Oracle.Syntax.Choosing where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

type Grammar = Reference.Grammar

type Quality = ChosenQuality.ChosenQuality Keyword.Keyword

-- | The choice of a quality by you. A card's name is a choice of its own.
choosing :: Quality -> Effect.Effect card ability
choosing q = case q of
  ChosenQuality.CardName f -> Effect.ChooseCardName ChooseCardName.MkChooseCardName {ChooseCardName.player = Reference.you, ChooseCardName.restriction = f, ChooseCardName.among = Nothing, ChooseCardName.selection = CardSelection.ByChoice, ChooseCardName.earlier = EarlierChoices.Forgotten, ChooseCardName.likeness = Nothing, ChooseCardName.bound = Nothing}
  _ -> electing (QualityChooser.Player Reference.you) q

-- | The choice of a quality by one player or each.
electing :: QualityChooser.QualityChooser -> Quality -> Effect.Effect card ability
electing who q = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = q, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = who, ChooseQuality.among = Nothing}

chosen :: Effect.Effect card ability -> Maybe Quality
chosen e = case e of
  Effect.ChooseCardName c -> Just (ChosenQuality.CardName (ChooseCardName.restriction c))
  Effect.ChooseQuality c -> Just (ChooseQuality.quality c)
  _ -> Nothing

-- | What later words call a quality.
kind :: Quality -> Maybe Scope.Choice
kind q = case q of
  ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) _ _ _ -> Just Scope.Color
  ChosenQuality.Subtype s | SubtypeChoice.ordinal s == ChoiceOrdinal.First -> Just (Scope.Subtype (SubtypeChoice.family s))
  ChosenQuality.CardType ChoiceOrdinal.First _ _ _ -> Just Scope.CardType
  ChosenQuality.CardName _ -> Just Scope.CardName
  ChosenQuality.Parity -> Just Scope.Parity
  _ -> Nothing

-- | "Choose a color", where the source chose none as it entered, which "the
-- chosen color" would be as well (CR 607.2d). What a Saga has chosen, one of its
-- chapters chose.
choose :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
choose =
  let apart s q = maybe False (\k -> Set.member (Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga)) (Scope.kinds s) || not (Foldable.any (Noun.alike k) (Scope.choices s))) (kind q)
      settle q s = case kind q of
        Nothing -> s
        Just k -> s {Scope.choices = Set.insert k (Scope.choices s), Scope.settled = Set.insert k (Scope.settled s)}
   in Grammar.choice [Grammar.embed choosing chosen . Grammar.before "choose " . Reference.noting settle $ Grammar.admitting apart quality, sided]

-- | "Choose left or right", for the source's other ability to ask of.
sided :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
sided = Grammar.exactly "choose left or right" (Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Word (Text.pack "left" :| [Text.pack "right"]), ChooseQuality.linked = True, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing})

-- | "Choose an opponent at random", whom "that player" then is (CR 608.2d).
randomly :: Grammar (Effect.Effect card ability)
randomly =
  let slot = SlotName.MkSlotName (Text.pack "opponent")
      pick = ChoosePlayerAtRandom.MkChoosePlayerAtRandom {ChoosePlayerAtRandom.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayerAtRandom.slot = slot, ChoosePlayerAtRandom.excluding = Nothing, ChoosePlayerAtRandom.whose = Nothing}
   in Reference.noting (\_ s -> s {Scope.person = Just slot, Scope.whom = Nothing}) $
        Grammar.partial (const (Just (Effect.ChoosePlayerAtRandom pick))) (\e -> case e of Effect.ChoosePlayerAtRandom p -> Monad.guard (p == pick); _ -> Nothing) (Grammar.word "choose an opponent at random")

-- | "Each player chooses a creature type", any of which is one "chosen this way".
everyone :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
everyone =
  let family = SubtypeFamily.CreatureType
   in Reference.noting (\_ s -> s {Scope.settled = Set.insert (Scope.Every family) (Scope.settled s)}) $
        Grammar.exactly "each player chooses a creature type" (electing (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat) (ChosenQuality.Subtype (SubtypeChoice.plain family)))

-- | A sentence that has what it says is of your choice chosen first: "creatures
-- of the creature type of your choice get +2/+2 until end of turn".
demanded :: (Eq card, Eq ability) => Grammar [Effect.Effect card ability] -> Grammar [Effect.Effect card ability]
demanded g =
  let choices = [(Scope.Color, ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice), (Scope.Subtype SubtypeFamily.CreatureType, ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType))]
      chosenFor s = Scope.demanded s >>= \k -> lookup k choices
   in g
        { Grammar.parse = \s t -> fmap (\(es, after, rest) -> (foldMap (pure . choosing) (chosenFor after) <> es, after {Scope.demanded = Nothing}, rest)) (Grammar.parse g s t),
          Grammar.render = \s es ->
            Grammar.render g s es <> do
              (k, q) <- choices
              e : rest <- [es]
              Monad.guard (e == choosing q)
              filter (Maybe.isNothing . Scope.demanded . snd) (Grammar.render g s {Scope.demanded = Just k} rest)
        }

-- | "Choose a letter", "choose a consonant" (CR 123.6d): kept for another
-- ability where the ability says no more (CR 607.2d).
letter :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
letter =
  let make linked among = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Letter ChoiceOrdinal.First among, ChooseQuality.linked = linked, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing}
      ending wanted g = g {Grammar.parse = \s t -> Monad.mfilter (\(_, _, rest) -> wanted == Text.null (Text.dropWhile (== '.') rest)) (Grammar.parse g s t)}
   in Grammar.choice $ do
        linked <- [True, False]
        (literal, among) <- [("a letter", Nothing), ("a consonant", Just (Text.pack "BCDFGHJKLMNPQRSTVWXYZ"))]
        [ending linked (Grammar.exactly ("choose " <> literal) (make linked among))]

quality :: Grammar Quality
quality =
  let creature = SubtypeChoice.plain SubtypeFamily.CreatureType
      -- CR 205.3m.
      besides, entering :: Grammar Quality
      besides =
        Grammar.embed
          (\t -> ChosenQuality.Subtype creature {SubtypeChoice.except = [t]})
          (\q -> case q of ChosenQuality.Subtype s | [t] <- SubtypeChoice.except s, SubtypeChoice.selection s == CardSelection.ByChoice -> Just t; _ -> Nothing)
          (Grammar.before "a creature type other than " (Grammar.spelled (fmap (\t -> (Subtype.subtypeWord t, t)) (filter (Maybe.isJust . Subtype.creatureTypeWord) Subtype.everyWorded))))
      entering =
        Grammar.partial
          (\r -> case r of EntryRewrite.ChooseQuality PlayerRelation.You q -> Monad.mfilter (Maybe.isJust . kind) (Just q); _ -> Nothing)
          (Just . EntryRewrite.ChooseQuality PlayerRelation.You)
          Static.choosable
   in Grammar.choice [entering, besides]

-- | "Each creature you control becomes that type until end of turn", of the type
-- chosen (CR 205.1a).
retype :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
retype =
  let make family ref = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.ChosenSubtype ChoiceOrdinal.First ChangeMode.Replace family, ModifyTarget.ref = ref, ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m -> Just (ModifyTarget.ref m)
        _ -> Nothing
      become number = case number of
        Oracle.Filter.Singular -> " becomes that type until end of turn"
        Oracle.Filter.Plural -> " become that type until end of turn"
      of_ number family = Noun.settling (Set.member (Scope.Subtype family)) (Grammar.embed (make family) match (Grammar.after (Reference.subject number) (become number)))
   in Grammar.choice (of_ <$> [Oracle.Filter.Singular, Oracle.Filter.Plural] <*> [SubtypeFamily.CreatureType, SubtypeFamily.BasicLandType, SubtypeFamily.LandType])

-- | "Choose a color. Add one mana of that color for each charge counter on ~":
-- what is chosen is the mana's color alone (CR 105.4).
mana :: (Eq card, Eq ability) => Grammar (Effect.Effect card ability)
mana =
  let add n =
        Effect.AddMana
          ManaAddition.MkManaAddition
            { ManaAddition.player = Reference.you,
              ManaAddition.production = ManaProduction.AnyColor ColorSpread.OneColor,
              ManaAddition.count = n,
              ManaAddition.retention = ManaRetention.Ordinary,
              ManaAddition.restriction = Nothing,
              ManaAddition.rider = Nothing,
              ManaAddition.whenSpent = Nothing,
              ManaAddition.choosesColor = False
            }
      one = Grammar.exactly "one mana of that color" (Quantity.Literal 1) :: Grammar Quantity.Quantity
   in Grammar.before "choose a color. add " $
        Grammar.embed add (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a); _ -> Nothing) (Grammar.choice [Count.scaled one, one, Grammar.before "an amount of mana of that color equal to " Count.amount])

-- | "Choose land or nonland. Seek a permanent card of the chosen kind": sought
-- according to which was chosen (CR 608.2d), in secret or not.
kindly :: Grammar [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)]
kindly =
  let words_ = fmap Text.pack ("land" :| ["nonland"])
      land = Filter.HasCardType CardType.Land
      of_ each e = case e of
        Effect.MoveToZone m | ObjectRef.RandomCard c <- MoveToZone.ref m -> Just (Effect.MoveToZone m {MoveToZone.ref = ObjectRef.RandomCard c {RandomCard.filter = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts (RandomCard.filter c)) <> [each])}})
        _ -> Nothing
      choice secret = case choosing (ChosenQuality.Word words_) of
        Effect.ChooseQuality c -> Effect.ChooseQuality c {ChooseQuality.secret = secret}
        e -> e
      make (secret, e) = do
        sought <- traverse (\(n, each) -> fmap (\x -> (Sentence.clause Optionality.Mandatory Nothing [x]) {Clause.condition = Just (Comparing.compares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly n)}) (of_ each e)) [(1, land), (2, Filter.Not land)]
        Just (Sentence.clause Optionality.Mandatory Nothing [choice secret] : sought)
      match cs = case fmap Sentence.effects cs of
        [[Effect.ChooseQuality q], [Effect.MoveToZone m], _] | ObjectRef.RandomCard c <- MoveToZone.ref m -> Just (ChooseQuality.secret q, Effect.MoveToZone m {MoveToZone.ref = ObjectRef.RandomCard c {RandomCard.filter = Noun.conjunction (List.delete land (Noun.conjuncts (RandomCard.filter c)))}})
        _ -> Nothing
   in Grammar.partial make (\cs -> Monad.mfilter ((== Just cs) . make) (match cs)) $
        Grammar.both
          (Grammar.choice [Grammar.exactly "choose land or nonland. " False, Grammar.exactly "secretly choose land or nonland. " True])
          (Grammar.after (Conjuring.seeks (\base _ -> base <> " ") Reference.you) " of the chosen kind")
