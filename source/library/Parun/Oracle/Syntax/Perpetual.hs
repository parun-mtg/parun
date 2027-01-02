{-# LANGUAGE Safe #-}

-- Alchemy's changes that follow a card from zone to zone, "perpetually", its
-- intensity among them, and its boons. Digital-only, so Arena's own text
-- is the authority.
module Parun.Oracle.Syntax.Perpetual where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Changing as Changing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Lending as Lending
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Changing.Grammar

type Effect = Changing.Effect

type Modification = Modification.Modification Changing.Ability

modify :: ObjectRef.ObjectRef -> Modification -> Effect
modify r m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Perpetual, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}

-- | What a change is said of: one description or several, or one at random of
-- what another takes in.
data Subject
  = These [ObjectRef.ObjectRef]
  | OneOf ObjectRef.ObjectRef
  | -- | "That creature and a random creature card in your hand".
    Beside ObjectRef.ObjectRef ObjectRef.ObjectRef
  deriving (Eq, Show)

-- | "It perpetually gets +1/+1 and gains haste", "creature cards in your hand
-- perpetually get +1/+1".
change :: Grammar [Modification] -> Mood.Mood -> Grammar [Effect]
change quotation mood =
  let slot = SlotName.MkSlotName (Text.pack "random")
      make (who, ms) = case who of
        These rs -> modify <$> rs <*> ms
        OneOf r -> drawing r : fmap (modify (ObjectRef.InSlot slot)) ms
        Beside one r -> drawing r : (modify <$> [one, ObjectRef.InSlot slot] <*> ms)
      drawing r = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.OneAmong CardSelection.AtRandom r, BindObjects.slot = slot, BindObjects.act = Nothing}
      match es = do
        let (random, changes) = case es of
              Effect.BindObjects b : rest | ObjectRef.OneAmong CardSelection.AtRandom r <- BindObjects.objects b -> (Just r, rest)
              _ -> (Nothing, es)
        each <- traverse (\e -> case e of Effect.ModifyTarget m -> Just (ModifyTarget.ref m, ModifyTarget.modification m); _ -> Nothing) changes
        first <- fmap fst (Maybe.listToMaybe each)
        let ms = fmap snd (takeWhile ((== first) . fst) each)
            whom = ListUtils.nubOrd (fmap fst each)
        who <- case (random, whom) of
          (Nothing, _) -> Just (These whom)
          (Just r, [_]) -> Just (OneOf r)
          (Just r, [one, _]) -> Just (Beside one r)
          _ -> Nothing
        Just (who, ms)
      -- A change to what a description takes in would turn on itself (CR 611.2c).
      steady (who, ms) = case who of
        These rs -> not (Foldable.any (\r -> case r of ObjectRef.EachMatching f -> Becoming.disturbed f ms; ObjectRef.TopOfLibrary t -> Foldable.length ms > 1 && Becoming.disturbed (TopOfLibrary.filter t) ms; _ -> False) rs)
        OneOf _ -> True
        Beside _ _ -> True
      verb number =
        let says one many = if mood == Mood.Had || number == Oracle.Filter.Plural then many else one
         in Grammar.choice
              [ Grammar.before (says "gets " "get ") (Grammar.only (Grammar.choice [Changing.resizing, Changing.booked])),
                Grammar.before (says "gains " "gain ") (Becoming.granted (Grammar.choice [quotation, prismatic, Grammar.exactly "this ability" [Modification.GainThisAbility]])),
                Grammar.before (says "gains " "gain ") (Grammar.only (Lending.priced "")),
                Grammar.before (says "becomes " "become ") (Becoming.described quotation Count.amount number),
                Grammar.before (says "has " "have ") (Grammar.only (Becoming.based Count.amount)),
                Grammar.before (says "loses " "lose ") Becoming.losing,
                Grammar.before (says "incorporates " "incorporate ") incorporated
              ]
      -- What was moved since it was named is another object (CR 400.7).
      still s who = case who of
        These rs -> not (Foldable.any (\r -> case r of ObjectRef.InSlot x -> Set.member x (Scope.moved s); ObjectRef.EachMatching f -> Scope.gathered s == Just f && Maybe.isJust (Scope.exiled s); _ -> False) rs)
        OneOf _ -> True
        Beside one _ -> still s (These [one])
      said number = Grammar.both (Grammar.after (Grammar.admitting still (subject number)) " perpetually ") (Becoming.joined Becoming.separate (verb number))
      -- What was picked at random is held where later words speak of it.
      picking es s = case es of
        Effect.BindObjects _ : _ -> s {Scope.filled = Set.insert slot (Scope.filled s)}
        _ -> s
   in Grammar.mentioning " perpetually " . Reference.noting picking . Grammar.embed make match . Grammar.admitting (const steady) $ Grammar.choice (rebased : whichever (said Oracle.Filter.Singular) : fmap said [Oracle.Filter.Singular, Oracle.Filter.Plural])

-- | "~ perpetually gains flying if that creature has flying. The same is true for
-- first strike and haste" (CR 702.1c), of an object named before.
sharing :: Grammar [Effect]
sharing =
  let gained slot k = Modification.GainKeywordsAmong k KeywordHolders.Bound (Filter.IsBound slot)
      make ((r, k), ((slot, l), ks)) = Monad.guard (k == l) *> Just (fmap (modify r . gained slot) (k : ks))
      match es = do
        each <- traverse (\e -> case e of Effect.ModifyTarget m | Modification.GainKeywordsAmong k KeywordHolders.Bound (Filter.IsBound slot) <- ModifyTarget.modification m -> Just (ModifyTarget.ref m, slot, k); _ -> Nothing) es
        case each of
          (r, slot, k) : rest@(_ : _) -> Monad.mfilter ((== Just es) . make) (Just ((r, k), ((slot, k), fmap (\(_, _, x) -> x) rest)))
          _ -> Nothing
   in Grammar.mentioning ". the same is true for " . Reference.forgetting . Grammar.partial make match $
        Grammar.both
          (Grammar.both (Grammar.after (Reference.subject Oracle.Filter.Singular) " perpetually gains ") (Grammar.after Static.designated " if "))
          (Grammar.both (Grammar.both (Grammar.after Reference.that " has ") Static.designated) (Grammar.before ". The same is true for " (Grammar.listed "and" Static.designated)))

-- | "If it's a creature card, it perpetually gets +1/+1", of a card put into a
-- hand, where no later instruction finds it to ask about (CR 400.7j): the change
-- is to what of it is one. "If the duplicate isn't a land card", of one conjured,
-- likewise.
whichever :: Grammar (Subject, [Modification]) -> Grammar (Subject, [Modification])
whichever said =
  let given :: (SlotName.SlotName -> Bool) -> Grammar Noun.Conjunct -> Grammar (Subject, [Modification])
      given apt what =
        Grammar.partial
          (\(f, (who, ms)) -> case who of These [ObjectRef.InSlot slot] | apt slot, not (Becoming.disturbed f ms) -> Just (These [ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot f False)], ms); _ -> Nothing)
          (\(who, ms) -> case who of These [ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot f False)] | apt slot -> Just (f, (These [ObjectRef.InSlot slot], ms)); _ -> Nothing)
          (Grammar.both (Grammar.after what ", ") said)
      denied = Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) (Cost.articled Noun.Card)
      copied = Grammar.admitting (\s _ -> Foldable.elem (Text.pack "duplicate") (Scope.called s))
   in Grammar.choice
        [ given Scope.isHanded (Grammar.before "if it's " (Cost.articled Noun.Card)),
          given (not . Scope.isHanded) (copied (Grammar.before "if the duplicate isn't " denied))
        ]

-- | "Target creature's base power perpetually becomes 0", "becomes equal to its
-- toughness", "its base power and toughness perpetually become 2/2" (CR 613.4b).
rebased :: Grammar (Subject, [Modification])
rebased =
  let make (r, (p, t)) = (These [r], [Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just p) t)])
      match (who, ms) = case (who, ms) of
        (These [r], [Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just p) t)]) -> Just (r, (p, t))
        _ -> Nothing
      power = Grammar.partial (\p -> Just (p, Nothing)) (\(p, t) -> Monad.guard (Maybe.isNothing t) *> Just p)
      size = Grammar.partial (Just . fmap Just) (\(p, t) -> fmap ((,) p) t)
      computed q = case q of
        Quantity.Literal _ -> False
        _ -> True
      -- What was moved since it was named is another object (CR 400.7).
      still s r = case r of ObjectRef.InSlot x -> Set.notMember x (Scope.moved s); _ -> True
      whose = Grammar.admitting still $ Grammar.choice [Reference.inSlot (Reference.pronoun "its"), Reference.possessed (Reference.subject Oracle.Filter.Singular)]
   in Grammar.embed make match $
        Grammar.choice
          [ Grammar.mentioning " base power perpetually becomes " $
              Grammar.both
                (Grammar.after whose " base power perpetually becomes ")
                (power (Grammar.choice [Number.amount, Grammar.before "equal to " (Grammar.admitting (const computed) Count.amount)])),
            Grammar.mentioning " base power and toughness perpetually become " $
              Grammar.both
                (Grammar.after whose " base power and toughness perpetually become ")
                (size (Grammar.both (Grammar.after Number.amount "/") Number.amount))
          ]

subject :: Oracle.Filter.Number -> Grammar Subject
subject number =
  let one = Grammar.embed (These . pure) (\w -> case w of These [r] -> Just r; _ -> Nothing)
      these = Grammar.embed These (\w -> case w of These rs -> Just rs; _ -> Nothing)
      copy = Grammar.admitting (\s _ -> Foldable.elem (Text.pack "duplicate") (Scope.called s))
      -- "That Elf", of a target Elf.
      kindly = Reference.inSlot (Reference.thatCalled (\s -> foldMap (foldMap subtypes . TargetSlot.filter) (Maybe.mapMaybe (\slot -> Map.lookup slot (Scope.slots s)) (Scope.antecedent s))))
      -- What was sacrificed, or just exiled, as the card it became (CR 400.7).
      became =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["it"],
            Grammar.parse = \s t -> Grammar.parse (itself s) s t,
            Grammar.render = \s slot -> Grammar.render (itself s) s slot
          }
      itself s =
        Reference.noting (\slot x -> x {Scope.unread = Set.delete slot (Scope.unread x), Scope.antecedent = [slot]}) . Grammar.choice . fmap (Grammar.exactly "it") $
          (Monad.guard (Foldable.null (Scope.antecedent s)) *> filter (== Target.becameSlot) (fmap snd (Scope.worded s))) <> foldMap (\(slot, many) -> Monad.guard (not many) *> [slot]) (Scope.exiled s)
      subtypes = Foldable.concatMap (\f -> case f of Filter.HasSubtype _ -> Noun.callings f; _ -> []) . Noun.conjuncts
      beside =
        Grammar.partial
          (\(r, rs) -> case rs of [c] -> Just (Beside r c); _ -> Nothing)
          (\w -> case w of Beside r c -> Just (r, [c]); _ -> Nothing)
          (Grammar.mentioning " and a random " (Grammar.both (Grammar.after (Grammar.choice [kindly, Reference.inSlot Reference.that]) " and ") (Grammar.before "a random " (cards Oracle.Filter.Singular))))
      ofYours = Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard"
   in case number of
        Oracle.Filter.Singular ->
          Grammar.choice
            [ one (Reference.inSlot (copy (Reference.pronoun "the duplicate"))),
              one (Reference.inSlot became),
              one (Reference.subject number),
              one (Reference.inSlot (ofYours number)),
              these (Grammar.before "each " (cards number)),
              one (Grammar.before "each " theirs),
              one (possessed "each " number),
              one (Reference.inSlot exiled),
              one topmost,
              Grammar.partial (\rs -> case rs of [r] -> Just (OneOf r); _ -> Nothing) (\w -> case w of OneOf r -> Just [r]; _ -> Nothing) (Grammar.before "a random " (cards number)),
              Grammar.embed OneOf (\w -> case w of OneOf r -> Just r; _ -> Nothing) (Grammar.before "a random " theirs)
            ]
        Oracle.Filter.Plural ->
          Grammar.choice
            [ one (Reference.inSlot (copy (Grammar.choice [Reference.pronouns "the duplicates", Reference.pronouns "those duplicates"]))),
              one (Reference.inSlot (Reference.pronouns "those cards")),
              one (Reference.subject number),
              one (Reference.inSlot (ofYours number)),
              beside,
              alongside,
              crowning,
              these (cards number),
              one banished,
              one owned,
              these mixed,
              these eachOf
            ]

-- | "They", the cards that several permanents just exiled have become (CR 400.7).
banished :: Grammar ObjectRef.ObjectRef
banished =
  let g = Reference.inSlot . Grammar.admitting (\s slot -> Scope.exiled s == Just (slot, True)) $ Grammar.MkGrammar {Grammar.opens = Grammar.starting ["they"], Grammar.parse = \s t -> foldMap (\(slot, _) -> Grammar.parse (Grammar.exactly "they" slot) s t) (Scope.exiled s), Grammar.render = \s slot -> Grammar.render (Grammar.exactly "they" slot) s slot}
   in Grammar.admitting (\s _ -> Maybe.isJust (Scope.gathered s)) g

-- | "~ and that creature", which the event befell.
alongside :: Grammar Subject
alongside =
  Grammar.partial
    (\(a, b) -> Monad.guard (a /= b) *> Just (These [ObjectRef.InSlot a, ObjectRef.InSlot b]))
    (\w -> case w of These [ObjectRef.InSlot a, ObjectRef.InSlot b] | a == Target.selfSlot -> Just (a, b); _ -> Nothing)
    (Grammar.both (Grammar.after Reference.source " and ") Reference.that)

-- | "~ and the topmost creature card in your library without flying".
crowning :: Grammar Subject
crowning =
  Grammar.mentioning " and the topmost " $
    Grammar.partial
      (\(slot, r) -> Just (These [ObjectRef.InSlot slot, r]))
      (\w -> case w of These [ObjectRef.InSlot slot, r@(ObjectRef.TopOfLibrary _)] | slot == Target.selfSlot -> Just (slot, r); _ -> Nothing)
      (Grammar.both (Grammar.after Reference.source " and ") topmost)

-- | "The exiled card", of a permanent just exiled.
exiled :: Grammar SlotName.SlotName
exiled = Reference.noting (\slot s -> s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing}) (Reference.banished False ["the exiled card"])

-- | "The topmost land card in your library", wherever in it that is.
topmost :: Grammar ObjectRef.ObjectRef
topmost =
  let plain = Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) " in your library"
      alone = Grammar.partial (Just . flip (,) ()) (Just . fst)
      qualified = Grammar.partial (Just . fst) (Just . flip (,) ()) (later Oracle.Filter.Singular (alone plain))
   in Grammar.embed
        (\f -> ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = Reference.you, TopOfLibrary.count = Quantity.Literal 1, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top, TopOfLibrary.filter = f})
        (\r -> case r of ObjectRef.TopOfLibrary t -> Just (TopOfLibrary.filter t); _ -> Nothing)
        (Grammar.before "the topmost " (Grammar.choice [plain, qualified]))

-- | "Nonland card in that player's hand", "in defending player's hand".
theirs :: Grammar ObjectRef.ObjectRef
theirs =
  let held (f, slot) = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.InSlot slot, EachCardInHiddenZone.filter = Just f}
      match r = case r of
        ObjectRef.EachCardInHiddenZone c | HiddenZone.Hand <- EachCardInHiddenZone.zone c, ZoneScope.InSlot slot <- EachCardInHiddenZone.scope c -> fmap (flip (,) slot) (EachCardInHiddenZone.filter c)
        _ -> Nothing
   in Grammar.mentioning " player's hand" . Grammar.embed held match $
        Grammar.both (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) (Grammar.before " in " (Grammar.after (Reference.possessed (Grammar.choice [Reference.thatPlayer, Reference.defender])) " hand"))

-- | "Creatures you control and creature cards in your hand".
mixed :: Grammar [ObjectRef.ObjectRef]
mixed =
  Grammar.mentioning " and " $
    Grammar.embed
      (uncurry (:))
      (\rs -> case rs of r@(ObjectRef.EachMatching _) : others@(_ : _) -> Just (r, others); _ -> Nothing)
      (Grammar.both (Grammar.after (Reference.every "" Oracle.Filter.Plural) " and ") (cards Oracle.Filter.Plural))

-- | "Each other Giant or Wizard you control and each Giant or Wizard card in your
-- hand", which as a list takes a plural verb.
eachOf :: Grammar [ObjectRef.ObjectRef]
eachOf =
  Grammar.mentioning " and each " $
    Grammar.embed
      (uncurry (:))
      (\rs -> case rs of r@(ObjectRef.EachMatching _) : others@(_ : _) -> Just (r, others); _ -> Nothing)
      (Grammar.both (Grammar.after (Reference.every "each " Oracle.Filter.Singular) " and ") (Grammar.before "each " (cards Oracle.Filter.Singular)))

-- | A move, after which "it perpetually gets +1/+1" is of the card it became,
-- one in a hand or on the battlefield being another object than what was returned
-- there (CR 400.7), or "it gains" an ability in exile. Of moves to those zones.
handed :: [Zone.Zone] -> Grammar Effect -> Grammar Effect
handed zones g =
  let moved e = case e of
        Effect.MoveToZone m | Maybe.isNothing (MoveToZone.slot m) -> fmap (\named -> (named, whither m)) (kept (MoveToZone.ref m))
        _ -> Nothing
      -- A slot's object, or one picked as it is moved, which no slot holds.
      kept ref = case ref of
        ObjectRef.InSlot slot -> Just (Just slot)
        ObjectRef.ChosenPermanents c | ChosenPermanents.count c == HowMany.one -> Just Nothing
        _ -> Nothing
      set slot e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
        _ -> e
      slotOf e = case e of
        -- Another exile's slot is 'Move.exiling''s.
        Effect.MoveToZone m | whither m, Maybe.isJust (kept (MoveToZone.ref m)) -> Monad.mfilter (\n -> not (exiles e) || Foldable.elem n Scope.handedSlots) (MoveToZone.slot m)
        _ -> Nothing
      whither m = Foldable.elem (MoveToZone.zone m) zones
      exiles e = case e of
        Effect.MoveToZone m -> MoveToZone.zone m == Zone.Exile
        _ -> False
      marked e s = maybe s (\(slot, _) -> s {Scope.moved = maybe id Set.insert slot (Scope.moved s)}) (moved e)
      became slot s = s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.filled = Set.insert slot (Scope.filled s)}
      -- Said of it, and not of what is conjured or named between.
      asked e rest =
        let (before, after) = Text.breakOn (Text.pack " perpetually ") rest
            duplicated = fst (Text.breakOn (Text.pack "conjure a duplicate of that card") rest)
            unnamed words_ = not (Foldable.any (\w -> Text.isInfixOf (Text.pack w) duplicated) (words_ :: [String]))
         in if exiles e then Text.isPrefixOf (Text.pack ". it gains \"") rest else (duplicated /= rest && unnamed ["conjure", "choose ", "seek ", "draft ", "target "]) || not (Text.null after) && Foldable.any (\w -> Text.isSuffixOf (Text.pack w) before) [" it", " its base power", " that card", " they", " those cards"] && not (Foldable.any (\w -> Text.isInfixOf (Text.pack w) before) ["conjure", "choose ", "seek ", "draft "])
      fresh s = take 1 (filter (\n -> Set.notMember n (Scope.filled s)) Scope.handedSlots)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            case moved e of
              Just (_, True) | asked e rest -> do
                slot <- foldMap pure (fresh after)
                pure (set (Just slot) e, let final = became slot (marked e after) in final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)
              _ -> pure (e, marked e after, rest),
          Grammar.render = \s e -> case slotOf e of
            Just slot -> let bare = set Nothing e in fmap (fmap (became slot . marked bare)) (Grammar.render g s bare)
            Nothing -> fmap (fmap (marked e)) (Grammar.render g s e)
        }

-- | "{1}{G}", which a card incorporating it costs more to cast, and whose colors
-- it is in addition to its others.
incorporated :: Grammar [Modification]
incorporated =
  let color s = case s of
        ManaSymbol.Generic _ -> Just []
        ManaSymbol.OfType (ManaType.Colored c) -> Just [c]
        _ -> Nothing
      make cost = do
        colors <- traverse color (ManaCost.unwrap cost)
        Just [Modification.IncreaseCost cost, Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (foldMap Set.fromList colors)]
      match ms = case ms of
        Modification.IncreaseCost cost : _ -> Monad.guard (make cost == Just ms) *> Just cost
        _ -> Nothing
   in Grammar.partial make match Cost.mana

-- | "Prismatic", which Arena words as mana spent on the card being of any color.
prismatic :: Grammar [Modification]
prismatic = Grammar.exactly "prismatic" [PhraseBook.prismatic]

-- | "Double team", the trigger Arena's reminder text words: "When this creature
-- attacks, conjure a duplicate into your hand, then both of them perpetually lose
-- double team." It is in no rulebook, so it is an ability cards name and not a
-- 'Parun.Types.Keyword.Keyword'. A token's never triggers
-- (docs/decisions/whether-a-token-with-double-team-conjures-a-duplicate.md).
doubleTeam :: TriggeredAbility.TriggeredAbility Card.Card Changing.Ability
doubleTeam =
  let name = AbilityName.MkAbilityName (Text.pack "doubleTeam")
      slot = SlotName.MkSlotName (Text.pack "duplicate")
      attacks = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = Filter.And [Filter.IsSource, Filter.Not Filter.IsToken]})
      conjuring =
        Effect.Conjure
          Conjure.MkConjure
            { Conjure.quantity = Conjure.defaultQuantity,
              Conjure.cards = ConjureCards.Duplicate (ObjectRef.InSlot Target.selfSlot),
              Conjure.selection = Conjure.defaultSelection,
              Conjure.drafted = False,
              Conjure.destination = ConjureDestination.Hand,
              Conjure.slot = Just slot,
              Conjure.conjurer = Reference.you,
              Conjure.owner = Nothing,
              Conjure.also = []
            }
      losing = fmap (\x -> modify (ObjectRef.InSlot x) (Modification.LoseNamedAbility name)) [Target.selfSlot, slot]
      does = Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [Mode.MkMode {Mode.clauses = Seq.singleton (Sentence.clause Optionality.Mandatory Nothing (conjuring : losing)), Mode.targetSlots = Map.empty}]
   in (Quotation.triggering attacks does) {TriggeredAbility.name = Just name}

-- | "Choose a creature card in your hand", or in your hand or graveyard, which
-- its holder looks at with no one else, so that the words after may speak of it.
chosen :: Grammar Effect
chosen =
  let looking (f, buried) = Effect.LookAt LookAt.MkLookAt {LookAt.ref = if buried then either_ f else inHand f, LookAt.slot = slot, LookAt.looker = Reference.you}
      inHand f = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = HowMany.one, ChosenCardInHand.onePer = Nothing}
      either_ f = ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.AllOf (held mine f :| [Return.buried mine f]))
      mine = Return.related PlayerRelation.You
      held scope f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = scope, EachCardInHiddenZone.filter = Just f}
      slot = SlotName.MkSlotName (Text.pack "chosenCard")
      match e = do
        l <- case e of
          Effect.LookAt l -> Just l
          _ -> Nothing
        found <- case LookAt.ref l of
          ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.filter c, False)
          ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.AllOf (_ :| [ObjectRef.EachCardInGraveyard c])) -> Just (EachCardInGraveyard.filter c, True)
          _ -> Nothing
        Monad.guard (looking found == e) *> Just found
   in Reference.noting (\e s -> Reference.bearing (foldMap (Noun.conjuncts . fst) (match e)) s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = False, Scope.loosed = Just slot, Scope.unread = Set.insert slot (Scope.unread s)}) . Grammar.embed looking match $
        let place = Grammar.spelled [(Text.pack " in your hand", False), (Text.pack " in your hand or graveyard", True)]
            from = Grammar.before "choose " (Grammar.both (Cost.articled Noun.Card) place)
         in Grammar.choice [from, later Oracle.Filter.Singular from]

-- | "Secretly choose a card in your graveyard", which no one else is told.
chosenBuried :: Grammar Effect
chosenBuried =
  let slot = SlotName.MkSlotName (Text.pack "chosenCard")
      looking f = Effect.LookAt LookAt.MkLookAt {LookAt.ref = ObjectRef.OneAmong CardSelection.ByChoice (Return.buried (Return.related PlayerRelation.You) f), LookAt.slot = slot, LookAt.looker = Reference.you}
      match e = case e of
        Effect.LookAt l | ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.EachCardInGraveyard c) <- LookAt.ref l -> let f = EachCardInGraveyard.filter c in Monad.guard (looking f == e) *> Just f
        _ -> Nothing
   in Reference.noting (\e s -> Reference.bearing (foldMap Noun.conjuncts (match e)) s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = False, Scope.loosed = Nothing, Scope.unread = Set.insert slot (Scope.unread s)}) . Grammar.embed looking match $
        Grammar.before "secretly choose " (Grammar.after (Cost.articled Noun.Card) " in your graveyard")

-- | "Choose a creature card in your hand or a creature you control", likewise of
-- either.
chosenEither :: Grammar Effect
chosenEither =
  let slot = SlotName.MkSlotName (Text.pack "chosenCard")
      looking (f, g) = Effect.LookAt LookAt.MkLookAt {LookAt.ref = ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.AllOf (held f :| [ObjectRef.EachMatching g])), LookAt.slot = slot, LookAt.looker = Reference.you}
      held f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = Return.related PlayerRelation.You, EachCardInHiddenZone.filter = Just f}
      match e = case e of
        Effect.LookAt l | ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.AllOf (ObjectRef.EachCardInHiddenZone c :| [ObjectRef.EachMatching g])) <- LookAt.ref l -> fmap (\f -> (f, g)) (EachCardInHiddenZone.filter c)
        _ -> Nothing
   in Reference.noting (\_ s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.loosed = Nothing, Scope.unread = Set.insert slot (Scope.unread s)}) . Grammar.mentioning " in your hand or a" . Grammar.embed looking match $
        Grammar.before "choose " (Grammar.both (Grammar.after (Cost.articled Noun.Card) " in your hand or ") (Cost.articled Noun.Permanent))

-- | "Choose up to two creature cards in your hand", likewise.
chosenSeveral :: Grammar Effect
chosenSeveral =
  let slot = SlotName.MkSlotName (Text.pack "chosenCard")
      looking (n, f) = Effect.LookAt LookAt.MkLookAt {LookAt.ref = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal n)), ChosenCardInHand.onePer = Nothing}, LookAt.slot = slot, LookAt.looker = Reference.you}
      match e = case e of
        Effect.LookAt l | ObjectRef.ChosenCardInHand c <- LookAt.ref l, HowMany.UpTo (Just (Quantity.Literal n)) <- ChosenCardInHand.count c -> let found = (n, ChosenCardInHand.filter c) in Monad.guard (looking found == e) *> Just found
        _ -> Nothing
   in Reference.noting (\e s -> Reference.bearing (foldMap (Noun.conjuncts . snd) (match e)) s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = True, Scope.loosed = Just slot, Scope.unread = Set.insert slot (Scope.unread s)}) . Grammar.embed looking match $
        Grammar.before "choose up to " (Grammar.both (Grammar.after Number.several " ") (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " in your hand"))

-- | Whether it is a choice of a card in hand.
isChoice :: Effect -> Bool
isChoice e = case e of
  Effect.LookAt l | ObjectRef.ChosenCardInHand _ <- LookAt.ref l -> True
  _ -> False

-- | "All creature cards you own", wherever they are (CR 108.2).
owned :: Grammar ObjectRef.ObjectRef
owned = possessed "all " Oracle.Filter.Plural

-- | The same after the word given: "each creature card you own".
possessed :: String -> Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
possessed opener number =
  Reference.noting (\r -> Reference.bearing (case r of ObjectRef.EachCard f -> Noun.conjuncts f; _ -> [])) $
    Grammar.partial
      (\(f, qs) -> Just (everywhere (Noun.conjuncts f <> qs)))
      (\r -> case r of ObjectRef.EachCard (Filter.And (f : fs)) | f == yours -> let (qs, ns) = List.partition Noun.isQualifier fs in Just (Noun.conjunction ns, qs); _ -> Nothing)
      -- "Creature cards you own with mana value 2 or less".
      (Grammar.before opener (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number)) " you own") (Noun.qualifiers Noun.Card number)))

yours :: Noun.Conjunct
yours = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)

everywhere :: [Noun.Conjunct] -> ObjectRef.ObjectRef
everywhere fs = ObjectRef.EachCard (Filter.And (yours : fs))

-- | "Creature cards in your hand and library", the cards of each zone apart.
cards :: Oracle.Filter.Number -> Grammar [ObjectRef.ObjectRef]
cards number =
  let mine = Return.related PlayerRelation.You
      within_ f zone = case zone of
        Zone.Graveyard -> Return.buried mine f
        Zone.Library -> hidden HiddenZone.Library f
        _ -> hidden HiddenZone.Hand f
      hidden zone f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = zone, EachCardInHiddenZone.scope = mine, EachCardInHiddenZone.filter = Just f}
      whence :: ZoneScope.ZoneScope -> ObjectRef.ObjectRef -> Maybe (Noun.Conjunct, Zone.Zone)
      whence scope r = case r of
        ObjectRef.EachCardInGraveyard c | EachCardInGraveyard.graveyards c == scope -> Just (EachCardInGraveyard.filter c, Zone.Graveyard)
        ObjectRef.EachCardInHiddenZone c | EachCardInHiddenZone.scope c == scope -> fmap (flip (,) (case EachCardInHiddenZone.zone c of HiddenZone.Hand -> Zone.Hand; HiddenZone.Library -> Zone.Library)) (EachCardInHiddenZone.filter c)
        _ -> Nothing
      match rs = do
        each <- traverse (whence mine) rs
        (f, _) <- Maybe.listToMaybe each
        Just (f, fmap snd each)
      places =
        Grammar.spelled
          [ (Text.pack " in your hand", [Zone.Hand]),
            (Text.pack " in your graveyard", [Zone.Graveyard]),
            (Text.pack " in your library", [Zone.Library]),
            (Text.pack " in your hand and graveyard", [Zone.Hand, Zone.Graveyard]),
            (Text.pack " in your hand and library", [Zone.Hand, Zone.Library]),
            (Text.pack " in your hand, library, and graveyard", [Zone.Hand, Zone.Library, Zone.Graveyard]),
            (Text.pack " in your graveyard, hand, and library", [Zone.Graveyard, Zone.Hand, Zone.Library])
          ]
   in Reference.noting (\rs s -> Reference.bearing (foldMap (Noun.conjuncts . fst) (match rs)) s {Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}) . Grammar.embed (\(f, zones) -> fmap (within_ f) zones) match $
        Grammar.choice [Grammar.both (Noun.filtered (Grammar.choice (Noun.phrase Noun.Card number : (Monad.guard (number == Oracle.Filter.Singular) *> [Noun.together Noun.Card])))) places, later number (Grammar.both (Noun.filtered (Noun.phrase Noun.Card number)) places), greatest number]

-- | "Creature card with the greatest mana value among creature cards in your hand".
greatest :: Oracle.Filter.Number -> Grammar (Noun.Conjunct, [Zone.Zone])
greatest number =
  let most = Noun.most CandidateScope.EveryCandidate Measure.ManaValue
   in Grammar.mentioning " with the greatest mana value among " $
        Grammar.partial
          (\(f, g) -> Monad.guard (f == g) *> Just (Noun.conjunction (Noun.conjuncts f <> [most]), [Zone.Hand]))
          (\(f, zones) -> let fs = Noun.conjuncts f; bare = Noun.conjunction (List.delete most fs) in Monad.guard (zones == [Zone.Hand] && Foldable.elem most fs) *> Just (bare, bare))
          (Grammar.both (Noun.filtered (Noun.phrase Noun.Card number)) (Grammar.before " with the greatest mana value among " (Grammar.closed (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " in your hand")))

-- | "Nonland cards in your hand with mana value 3 or less", what a description
-- ends with said after where the cards are.
later :: Oracle.Filter.Number -> Grammar (Noun.Conjunct, a) -> Grammar (Noun.Conjunct, a)
later number g =
  Grammar.partial
    (\((f, a), qs) -> Monad.guard (not (Foldable.null qs)) *> Just (Noun.conjunction (Noun.conjuncts f <> qs), a))
    (\(f, a) -> let (qs, fs) = List.partition Noun.isQualifier (Noun.conjuncts f) in Monad.guard (not (Foldable.null qs)) *> Just ((Noun.conjunction fs, a), qs))
    (Grammar.both g (Noun.qualifiers Noun.Card number))

-- | "~ intensifies", "cards you own named ~ intensify", "all Chorus cards you own
-- intensify".
intensifies :: Grammar Effect
intensifies =
  let one = Grammar.after (Reference.inSlot (Reference.again Reference.source it)) " intensifies"
      -- Whatever else was named last, what has intensity is the source.
      it =
        Grammar.choice
          [ Grammar.admitting (const (== Target.selfSlot)) (Reference.pronoun "it"),
            Grammar.admitting (\s _ -> Foldable.notElem Target.selfSlot (Scope.antecedent s)) (Scope.rarely (Reference.noting (const (Reference.reading Target.selfSlot)) (Grammar.exactly "it" Target.selfSlot)))
          ]
      named =
        Grammar.partial
          (\name -> Just (everywhere [Filter.HasName name]))
          (\r -> case r of ObjectRef.EachCard (Filter.And [f, Filter.HasName name]) | f == yours -> Just name; _ -> Nothing)
          (Grammar.before "cards you own named " (Grammar.after Reference.cardName " intensify"))
      titled r = case r of ObjectRef.EachCard (Filter.And [_, Filter.HasName _]) -> True; _ -> False
      by = Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.before " by " Number.amount]
   in Grammar.embed
        (\(r, n) -> modify r (Modification.Intensify n))
        (\e -> case e of Effect.ModifyTarget m | Modification.Intensify n <- ModifyTarget.modification m -> Just (ModifyTarget.ref m, n); _ -> Nothing)
        (Grammar.both (Grammar.choice [one, named, Grammar.after (Grammar.admitting (const (not . titled)) owned) " intensify"]) by)

-- | "Note that excess damage, then you get a one-time boon with ...", whose
-- "the noted number" is that damage.
notedBoon :: Grammar [Modification] -> Grammar Effect
notedBoon quotation =
  let given s = Grammar.choice (foldMap (\slot -> [Reference.noting (\_ x -> Reference.reading slot x {Scope.noted = Scope.noted s}) (Reference.supposing (\x -> x {Scope.noted = Just slot}) (boon quotation Reference.you))]) (Scope.excess s))
      told = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (given s) s t, Grammar.render = \s e -> Grammar.render (given s) s e}
   in Grammar.before "note that excess damage, then you get " told

-- | "A one-time boon with \"When you cast a creature spell, ...\"", an ability of
-- no object that triggers so many times, after what its getter gets.
boon :: Grammar [Modification] -> PlayerRef.PlayerRef -> Grammar Effect
boon quotation who =
  let make (uses, t) =
        Effect.ArmDelayedTrigger
          (Reflexive.holding (Reflexive.heldName t))
            { ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered t),
              ArmDelayedTrigger.boon = Just (Boon.MkBoon who uses)
            }
      often = Grammar.spelled (fmap (\n -> (Prose.cardinal (toInteger n) <> Text.pack "-time", n)) [1 .. 20 :: Natural.Natural]) :: Grammar Natural.Natural
      quoted = Grammar.partial (\ms -> case ms of [Modification.GainAbility (GrantedAbility.Triggered t)] -> Just t; _ -> Nothing) (\t -> Just [Modification.GainAbility (GrantedAbility.Triggered t)]) quotation
   in Reference.supposing (\s -> s {Scope.bearer = Set.empty}) $
        Grammar.embed make (\e -> case e of Effect.ArmDelayedTrigger a | Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a, Just b <- ArmDelayedTrigger.boon a -> Just (Boon.uses b, t); _ -> Nothing) (Grammar.before "a " (Grammar.both often (Grammar.before " boon with " quoted)))
