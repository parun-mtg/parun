{-# LANGUAGE Safe #-}

-- | What an instruction did "this way", which later words ask the number of or
-- whether there was any: "for each creature destroyed this way", "if a land card
-- was milled this way" (CR 608.2c).
module Parun.Oracle.Syntax.Doing where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor as Functor
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | What an instruction holds of what it was done to, for words after it.
data Hold = MkHold
  { -- | What it holds them in now.
    held :: Maybe SlotName.SlotName,
    -- | The instruction holding them in another slot, or in none.
    holding :: Maybe SlotName.SlotName -> Effect,
    -- | What the words after say was done, the slot left to fill in.
    deed :: Scope.Deed
  }

-- | Every hold an instruction has, by what later words may say of it.
holds :: Scope.Scope -> Effect -> [Hold]
holds s e = case e of
  Effect.Destroy d ->
    let named make slot = Effect.Destroy d {Destroy.permanents = fmap make slot}
        base = described s (Destroy.ref d)
        did make verbs slot = MkHold slot (named make) (doing verbs BoundReading.AsBound Noun.Permanent base) {Scope.subject = subject (Destroy.ref d)}
        destroyed = did DestroyedPermanents.Destroyed ["destroyed"]
        died = did DestroyedPermanents.Died ["put into a graveyard", "died"]
        permanents = case Destroy.permanents d of
          Nothing -> [destroyed Nothing, died Nothing]
          Just (DestroyedPermanents.Destroyed slot) -> [destroyed (Just slot)]
          Just (DestroyedPermanents.Died slot) -> [died (Just slot)]
     in permanents <> interred (Destroy.buried d) (\slot -> Effect.Destroy d {Destroy.buried = slot})
  Effect.MoveToZone m
    | Just carded <- cards (MoveToZone.zone m) s (MoveToZone.ref m),
      Just verbs <- lookup (MoveToZone.zone m) ([(Zone.Exile, ["exiled", "put into exile"]), (Zone.Hand, ["returned"])] <> (Monad.guard (several (MoveToZone.ref m)) *> [(Zone.Battlefield, ["returned"])])) ->
        -- What was a permanent is asked as it last was there (CR 608.2h).
        let (reading, kind) = if carded then (BoundReading.AsBound, Noun.Card) else (BoundReading.BeforeMove, Noun.Permanent)
            whole slot = if Maybe.isNothing slot && Effect.MoveToZone m {MoveToZone.slot = Nothing} == allGraveyards then Effect.ExileAllGraveyards else Effect.MoveToZone m {MoveToZone.slot = slot}
         in [MkHold (MoveToZone.slot m) whole (doing verbs reading kind (described s (MoveToZone.ref m))) {Scope.subject = Monad.guard (not carded || MoveToZone.zone m == Zone.Hand) *> subject (MoveToZone.ref m), Scope.exhumed = carded && MoveToZone.zone m == Zone.Exile}]
  Effect.ExileAllGraveyards -> holds s allGraveyards
  Effect.Mill m
    | Maybe.isNothing (Mill.tally m) ->
        let hold = MkHold (Mill.slot m) (\slot -> Effect.Mill m {Mill.slot = slot})
            milled = doing ["milled"] BoundReading.AsBound Noun.Card []
            whose = case Mill.player m of
              p | p == Reference.you -> "your"
              PlayerRef.Relative _ -> "a"
              _ -> "their"
         in [hold milled, hold milled {Scope.participles = Text.pack ("put into " <> whose <> " graveyard") : (Monad.guard (whose == "a") *> [Text.pack "put into graveyards"]), Scope.besides = [Filter.IsInZone Zone.Graveyard]}]
  Effect.Discard (Discard.Counted c) -> [MkHold (CountedDiscard.discarded c) (\slot -> Effect.Discard (Discard.Counted c {CountedDiscard.discarded = slot})) (doing ["discarded"] BoundReading.AsBound Noun.Card []) {Scope.by = Just (CountedDiscard.player c)}]
  Effect.Discard (Discard.These c) -> [MkHold (TheseDiscard.discarded c) (\slot -> Effect.Discard (Discard.These c {TheseDiscard.discarded = slot})) (doing ["discarded"] BoundReading.AsBound Noun.Card []) {Scope.by = case TheseDiscard.cards c of ObjectRef.RandomCard r -> Just (RandomCard.player r); _ -> Nothing}]
  Effect.Discard (Discard.AnyNumber c) | AnyNumberDiscard.player c /= Reference.you -> [MkHold (AnyNumberDiscard.discarded c) (\slot -> Effect.Discard (Discard.AnyNumber c {AnyNumberDiscard.discarded = slot})) (doing ["discarded"] BoundReading.AsBound Noun.Card []) {Scope.by = Just (AnyNumberDiscard.player c)}]
  Effect.Draw d ->
    let drawn_ verb = (doing [verb] BoundReading.AsBound Noun.Card []) {Scope.by = Just (Draw.player d)}
     in [MkHold (Draw.counted d) (\slot -> Effect.Draw d {Draw.counted = slot}) (drawn_ "drawn"), MkHold (Draw.drawers d) (\slot -> Effect.Draw d {Draw.drawers = slot}) (drawn_ "drew")]
  Effect.Search x | Foldable.elem (Search.destination x) [SearchDestination.Hand, SearchDestination.RevealThenHand], Search.searcher x == Reference.you -> [MkHold (Search.slot x) (\slot -> Effect.Search x {Search.slot = slot}) (doing ["put into your hand"] BoundReading.AsBound Noun.Card []) {Scope.by = Just Reference.you}]
  Effect.PlayerSacrifices x -> [MkHold (PlayerSacrifices.permanents x) (\slot -> Effect.PlayerSacrifices x {PlayerSacrifices.permanents = slot}) (doing ["sacrificed"] BoundReading.AsBound Noun.Permanent (Noun.conjuncts (PlayerSacrifices.filter x))) {Scope.by = Just (PlayerSacrifices.players x)}] <> interred (PlayerSacrifices.buried x) (\slot -> Effect.PlayerSacrifices x {PlayerSacrifices.buried = slot})
  _ -> []

-- | "Exile all graveyards" as the move it is, which alone can hold what it moved.
allGraveyards :: Effect
allGraveyards =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer), EachCardInGraveyard.filter = Filter.And []},
        MoveToZone.zone = Zone.Exile,
        MoveToZone.riders = EntryRiders.defaultValue,
        MoveToZone.slot = Nothing,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = LibraryPlacement.defaultValue,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | The cards permanents became in graveyards, which are other objects (CR
-- 400.7).
interred :: Maybe SlotName.SlotName -> (Maybe SlotName.SlotName -> Effect) -> [Hold]
interred slot make =
  let anywhere = doing ["put into a graveyard", "put into graveyards"] BoundReading.AsBound Noun.Card []
   in [MkHold slot make anywhere, MkHold slot make anywhere {Scope.participles = [Text.pack "put into your graveyard"], Scope.besides = [Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]}]

doing :: [String] -> BoundReading.BoundReading -> Noun.Kind -> [Noun.Conjunct] -> Scope.Deed
doing verbs reading kind base = Scope.MkDeed {Scope.participles = fmap Text.pack verbs, Scope.reading = reading, Scope.carded = kind == Noun.Card, Scope.already = base, Scope.besides = [], Scope.subject = Nothing, Scope.by = Nothing, Scope.exhumed = False, Scope.done = SlotName.MkSlotName Text.empty}

-- | The one object an instruction is done to, which "it" still is.
subject :: ObjectRef.ObjectRef -> Maybe SlotName.SlotName
subject r = case r of
  ObjectRef.InSlot slot -> Just slot
  _ -> Nothing

-- | Whether what is named is cards, not permanents. Nothing where that is not
-- known, or is said by other words: a pile's, or those of a return of any number.
cards :: Zone.Zone -> Scope.Scope -> ObjectRef.ObjectRef -> Maybe Bool
cards zone s r = case r of
  ObjectRef.InSlot slot
    | fmap fst (Scope.interred s) == Just slot -> Just True
    | fmap fst (Scope.exposed s) == Just slot -> Just True
    | Foldable.elem slot (Scope.targeted s) -> Just False
  ObjectRef.EachCardInGraveyard _ -> Just True
  ObjectRef.ChosenCardInGraveyard _ -> Just True
  ObjectRef.ChosenCardFromAmong c | Foldable.elem (ChosenCardFromAmong.slot c) (fmap Scope.done (Scope.deeds s)) -> Just True
  ObjectRef.AllOf refs | carded :| others <- fmap (cards zone s) refs, Foldable.all (== carded) others -> carded
  ObjectRef.EachMatching _ -> Just False
  ObjectRef.ChosenPermanents c | zone == Zone.Exile || ChosenPermanents.count c /= HowMany.UpTo Nothing -> Just False
  _ -> Nothing

-- | Whether it is one of each of several kinds.
several :: ObjectRef.ObjectRef -> Bool
several r = case r of
  ObjectRef.AllOf _ -> True
  _ -> False

-- | What the instruction itself says each is, which later words need not.
described :: Scope.Scope -> ObjectRef.ObjectRef -> [Noun.Conjunct]
described s r = case r of
  ObjectRef.InSlot slot | Just slot == fmap snd (List.unsnoc (Scope.targeted s)) -> Set.toList (Scope.bearer s)
  ObjectRef.EachMatching f -> Noun.conjuncts f
  ObjectRef.EachCardInGraveyard c -> Noun.conjuncts (EachCardInGraveyard.filter c)
  _ -> []

-- | What the one object an instruction is done to is called, where it is done
-- to one: "discard a card", "target player sacrifices a creature".
sole :: Effect -> Maybe [Text.Text]
sole e =
  let alone who = case who of
        PlayerRef.Relative _ -> who == Reference.you
        _ -> True
      single who n nouns = Monad.guard (alone who && n == Quantity.Literal 1) *> Just nouns
      card = [Text.pack "card"]
   in case e of
        Effect.PlayerSacrifices x -> single (PlayerSacrifices.players x) (PlayerSacrifices.quantity x) (Noun.callings (PlayerSacrifices.filter x) <> [Text.pack "permanent"])
        Effect.Discard (Discard.Counted c) -> single (CountedDiscard.player c) (CountedDiscard.quantity c) card
        Effect.Discard (Discard.These c) | ObjectRef.RandomCard r <- TheseDiscard.cards c -> single (RandomCard.player r) (RandomCard.count r) card
        Effect.Mill m -> single (Mill.player m) (Mill.quantity m) card
        _ -> Nothing

-- | An instruction that holds what it did where later words ask.
kept :: Grammar Effect -> Grammar Effect
kept g =
  let named e slot h s = s {Scope.deeds = (deed h) {Scope.done = slot, Scope.subject = Monad.mplus (Scope.subject (deed h)) (alone e slot h)} : Scope.deeds s, Scope.filled = Set.insert slot (Scope.filled s)}
      -- The one thing it was done to is what is held.
      alone e slot h = Monad.guard (Maybe.isJust (sole e) && Scope.reading (deed h) == BoundReading.AsBound) *> Just slot
      -- "The creature exiled this way", which the instruction named itself, so
      -- that nothing need hold it.
      told s h = fmap (\slot -> (fmap (\(noun, verb) -> Text.pack "the " <> noun <> Text.pack " " <> verb <> Text.pack " this way") ((,) Functor.<$> (if Scope.carded (deed h) then [Text.pack "card", Text.pack "creature card"] else calling s) <*> Scope.participles (deed h)), slot)) (Scope.subject (deed h))
      calling s = Text.pack "permanent" : Noun.callings (Noun.conjunction (Set.toList (Scope.bearer s)))
      saying text s e = do
        w <- take 1 (filter (Foldable.any (\w -> Text.isInfixOf w text) . fst) (Maybe.mapMaybe (told s) (holds s e)))
        [remembering w s]
      remembering w s = s {Scope.gone = w : Scope.gone s}
      -- Who could not discard is asked of what was (CR 101.3).
      unable rest h = Foldable.elem (Text.pack "discarded") (Scope.participles (deed h)) && Foldable.any (\w -> Text.isInfixOf (Text.pack w) rest) ["opponent who can't", "opponents who can't"]
      asked rest h = unable rest h || active rest h || shirked rest h || performed rest h || Foldable.any (\verb -> Text.isInfixOf (verb <> Text.pack " this way") (if Scope.carded (deed h) then rest else Text.replace unregenerated Text.empty (if Maybe.isNothing (Scope.subject (deed h)) && draws rest then rest else Text.replace partings Text.empty rest))) (Scope.participles (deed h))
      -- "If you discarded a land card this way", "when you discard a card this
      -- way".
      active rest h = Foldable.any (\part -> Text.isSuffixOf (Text.pack " this way") part && Foldable.any (\base -> Foldable.any (\who -> Text.isInfixOf (Text.pack (who <> " " <> base)) part) ["you", "player", "they"]) (bases (deed h))) (Text.split (\c -> c == ',' || c == '.') rest)
      bases d = Maybe.mapMaybe (\verb -> lookup (Text.unpack verb) presents) (Scope.participles d)
      -- "If you don't draw a card this way".
      shirked rest h = Foldable.any (\w -> Text.isInfixOf (Text.pack w) rest && Text.isInfixOf (Text.pack " this way, ") rest) (Foldable.concatMap shirks (Scope.participles (deed h)))
      -- "Each player who discarded a card this way".
      performed rest h = Foldable.any (\w -> Foldable.any (Text.isInfixOf (Text.pack " this way") . Text.takeWhile (/= '.')) (drop 1 (Text.splitOn (Text.pack w) rest))) (foldMap (\verb -> fmap (\w -> " who " <> w <> " ") (pastOf verb) <> foldMap (\w -> [" who didn't " <> w <> " "]) (lookup verb presents)) (fmap Text.unpack (Scope.participles (deed h))))
      -- "Sacrifice a creature. You gain life equal to that creature's toughness":
      -- the one thing it was done to, which is then the object named last.
      done h w = fmap (\verb -> Text.pack "the " <> verb <> Text.pack " " <> w) (Scope.participles (deed h))
      spoken h w = (Text.pack "that " <> w) : done h w
      pointed e slot h nouns s = (named e slot h s) {Scope.antecedent = [slot], Scope.called = nouns, Scope.worded = [(Foldable.concatMap (done h) nouns, slot)], Scope.gathered = Nothing, Scope.plural = False}
      name h = Text.takeWhile (/= ' ') (Foldable.fold (take 1 (Scope.participles (deed h))))
      fresh s h = take 1 (filter (\n -> Set.notMember n (Scope.filled s)) (fmap SlotName.MkSlotName (name h : fmap (\n -> name h <> Text.pack (show n)) [2 :: Integer ..])))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            let aimed = do
                  nouns <- foldMap pure (sole e)
                  h <- take 1 (holds after e)
                  Monad.guard (Foldable.any (\w -> Text.isInfixOf w rest) (Foldable.concatMap (spoken h) nouns))
                  Monad.guard (Maybe.isNothing (held h))
                  slot <- fresh after h
                  let final = pointed e slot h nouns after
                  [(e, after, rest), (holding h (Just slot), final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
                one (x, s1) h = case held h of
                  Just slot -> [(x, named x slot h s1)]
                  Nothing -> do
                    slot <- fresh s1 h
                    let final = named x slot h s1
                    [(holding h (Just slot), final {Scope.unread = Set.insert slot (Scope.unread final)})]
                asking wanted (x, s1) = Foldable.concatMap (one (x, s1)) (filter (\h -> asked rest h && wanted h) (holds s1 x))
                singly = asking (const True) (e, after)
                -- The permanents, and the cards they became.
                both_ = asking (not . Scope.carded . deed) (e, after) >>= asking (\h -> Scope.carded (deed h) && Maybe.isNothing (held h))
            case fmap (\(x, s1) -> (x, s1, rest)) (singly <> both_) <> fmap (\s1 -> (e, s1, rest)) (saying rest after e) of
              [] -> Attempt.each (if Foldable.null aimed then [(e, after, rest)] else aimed)
              found -> Attempt.each found,
          Grammar.render = \s e -> do
            let bare x = maybe x (\h -> bare (holding h Nothing)) (Foldable.find (Maybe.isJust . held) (holds s x))
            (t, after) <- ListUtils.nubOrd (Grammar.render g s e <> Grammar.render g s (bare e))
            let whole = Foldable.foldr (\h final -> Foldable.foldr (\slot -> named e slot h) final (held h)) after (holds after e)
                singly = do
                  nouns <- foldMap pure (sole e)
                  h <- take 1 (holds after e)
                  slot <- foldMap pure (held h)
                  [pointed e slot h nouns after]
            fmap ((,) t) (whole : singly <> fmap (\w -> remembering w whole) (take 1 (Maybe.mapMaybe (told whole) (holds whole e))))
        }

-- | "Put one of them into your hand and the rest into your graveyard", what went
-- to either of which later words may ask: "each card put into your graveyard this
-- way", "if you put a land card into your hand this way".
housed :: Grammar [Effect] -> Grammar [Effect]
housed g =
  let zones = [(Zone.Hand, "put into your hand"), (Zone.Graveyard, "put into your graveyard"), (Zone.Battlefield, "put onto the battlefield")]
      slot = SlotName.MkSlotName (Text.pack "housed")
      -- Each place in the list, what went there and the list without a name for it.
      places es = do
        (before_, Effect.MoveToZone m : after) <- fmap (\n -> List.splitAt n es) [0 .. Foldable.length es - 1]
        verb <- foldMap pure (lookup (MoveToZone.zone m) zones)
        Monad.guard (piled (MoveToZone.ref m))
        [(verb, (MoveToZone.zone m, MoveToZone.slot m), \name -> before_ <> (Effect.MoveToZone m {MoveToZone.slot = name} : after))]
      piled r = case r of
        ObjectRef.InSlot _ -> True
        ObjectRef.ChosenCardFromAmong _ -> True
        ObjectRef.EachCardFromAmong _ -> True
        _ -> False
      -- A hand hides what it holds, which is asked of as it was before.
      named name zone verb s = s {Scope.deeds = (doing [verb] (if zone == Zone.Hand then BoundReading.BeforeMove else BoundReading.AsBound) (if zone == Zone.Battlefield then Noun.Permanent else Noun.Card) []) {Scope.done = name, Scope.besides = Monad.guard (zone /= Zone.Hand) *> [Filter.IsInZone zone], Scope.by = Just Reference.you} : Scope.deeds s, Scope.filled = Set.insert name (Scope.filled s)}
      asked rest verb = Text.isInfixOf (Text.pack (verb <> " this way")) rest || Foldable.any (\part -> Text.isInfixOf (Text.pack "you put ") part && Text.isSuffixOf (Text.pack (drop 4 verb <> " this way")) part) (Text.split (\c -> c == ',' || c == '.') rest)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (es, after, rest) <- Grammar.parse g s t
            let found = do
                  (verb, (zone, name), with) <- places es
                  Monad.guard (asked rest verb && Maybe.isJust (Scope.pile s))
                  case name of
                    Just already -> [(es, named already zone verb after, rest)]
                    Nothing -> do
                      Monad.guard (Set.notMember slot (Scope.filled after))
                      let final = named slot zone verb after
                      [(with (Just slot), final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each (if Foldable.null found then [(es, after, rest)] else found),
          Grammar.render = \s es ->
            Grammar.render g s es <> do
              (verb, (zone, Just name), with) <- places es
              fmap (fmap (named name zone verb)) (ListUtils.nubOrd (Grammar.render g s es <> Grammar.render g s (with Nothing)))
        }

-- | The words 'Parun.Oracle.Syntax.Conditional.unregenerated' reads, which ask
-- nothing.
unregenerated :: Text.Text
unregenerated = Text.pack " destroyed this way can't be regenerated"

-- | The words 'parting' reads.
partings :: Text.Text
partings = Text.pack " exiled this way, its controller"

-- | Whether they are words 'drawn' reads.
draws :: Text.Text -> Bool
draws = Text.isInfixOf (partings <> Text.pack " draws a card")

-- | Permanents exiled, targets or all of a description, each of whose controllers
-- the words after ask: "for each creature exiled this way, its controller ...".
-- They are held from before they
-- move, being other objects after (CR 400.7).
parting :: Grammar [Effect] -> Grammar [Effect]
parting g =
  let slot = SlotName.MkSlotName (Text.pack "exiled")
      exiles e = case e of
        Effect.MoveToZone m
          | MoveToZone.zone m == Zone.Exile,
            Maybe.isNothing (MoveToZone.slot m) ->
              Just m
        _ -> Nothing
      spreads s r = case r of
        ObjectRef.EachMatching _ -> True
        _ -> Foldable.any (\target -> Foldable.elem target (Scope.targeted s)) (subject r)
      bound :: ObjectRef.ObjectRef -> Effect
      bound r = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = r, BindObjects.slot = slot, BindObjects.act = Nothing}
      named r s = s {Scope.deeds = (doing ["exiled"] BoundReading.AsBound Noun.Permanent (described s r)) {Scope.done = slot} : Scope.deeds s, Scope.filled = Set.insert slot (Scope.filled s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (es, after, rest) <- Grammar.parse g s t
            let loosed = do
                  [e] <- [es]
                  m <- foldMap pure (exiles e)
                  Monad.guard (cards Zone.Exile after (MoveToZone.ref m) == Just False && spreads after (MoveToZone.ref m) && Set.notMember slot (Scope.filled after))
                  [([bound (MoveToZone.ref m), Effect.MoveToZone m {MoveToZone.ref = ObjectRef.InSlot slot}], let final = named (MoveToZone.ref m) after in final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each (if Text.isInfixOf partings rest && not (Foldable.null loosed && draws rest) then loosed else [(es, after, rest)]),
          Grammar.render = \s es -> case es of
            [Effect.BindObjects b, e]
              | Just m <- exiles e,
                MoveToZone.ref m == ObjectRef.InSlot slot,
                bound (BindObjects.objects b) == Effect.BindObjects b ->
                  fmap (fmap (named (BindObjects.objects b))) (Grammar.render g s [Effect.MoveToZone m {MoveToZone.ref = BindObjects.objects b}])
            _ -> Grammar.render g s es
        }

-- | "If a land card was milled this way", "if two or more creatures are
-- destroyed this way", "if you discarded a land card this way".
happened :: Grammar Condition.Type.Condition
happened =
  let counts d extra ((comparison, k), f) = Comparing.compares (Quantity.Count (Count.done d (Noun.conjunction (Noun.conjuncts f <> extra)))) comparison k
      uncounted d extra c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> do
          fs <- fmap Noun.conjuncts (Count.undone d n)
          Monad.guard (Foldable.all (\f -> Foldable.elem f fs) extra)
          [((comparison, k), Noun.conjunction (fs List.\\ extra))]
        _ -> []
      -- A number of some description, and the words around it.
      asking d extra said = Grammar.MkGrammar {Grammar.opens = Grammar.opens said, Grammar.parse = \s t -> fmap (\(x, after, rest) -> (counts d extra x, after, rest)) (Grammar.parse said s t), Grammar.render = \s c -> Foldable.concatMap (Grammar.render said s) (uncounted d extra c)}
      some d = Comparing.anySome (kindOf d)
      agreeing d =
        let -- CR 700.4.
            dying verb = verb == Text.pack "died"
            way tense verb = " " <> (if dying verb then "" else tense <> " ") <> Text.unpack verb <> " this way"
            one ((_, k), _) = k == 1
         in do
              verb <- Scope.participles d
              (tense, number) <- if dying verb then [("", True), ("", False)] else [("was", True), ("is", True), ("were", False), ("are", False)]
              asking d [] (Grammar.admitting (const ((== number) . one)) (Grammar.closed (some d) (way tense verb)))
                -- "If a creature you controlled was destroyed this way", asked of it as it was.
                : ( Monad.guard (not (Scope.carded d) && tense == "was")
                      *> [asking d [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)] (Grammar.admitting (const (\x -> one x && not (Foldable.any Noun.isHeld (Noun.conjuncts (snd x))))) (Grammar.closed (some d) (" you controlled" <> way tense verb)))]
                  )
      -- Said of who did it, which is asked only where others did too.
      doing_ s d = do
        verb <- Scope.participles d
        (who, base, extra) <- actors s d verb
        ending <- [Text.unpack verb, base]
        [asking d extra (Grammar.before (who <> " " <> ending <> " ") (Grammar.closed (some d) " this way"))]
      -- "You put a land card into your hand this way".
      placing d = do
        final <- Maybe.mapMaybe (Text.stripPrefix (Text.pack "put ")) (Scope.participles d)
        Monad.guard (Scope.by d == Just Reference.you)
        [asking d [] (Grammar.before "you put " (Grammar.closed (some d) (" " <> Text.unpack final <> " this way")))]
      -- "You don't draw a card this way", "you didn't put a card into your hand this
      -- way".
      shirking d = do
        verb <- Scope.participles d
        who <- foldMap pure (Scope.by d)
        Monad.guard (who == Reference.you)
        let nothing = Comparing.compares (Quantity.BoundCount (Scope.done d)) Comparison.Exactly 0
        fmap (\w -> Grammar.exactly (w <> "a card" <> foldMap (" " <>) (List.stripPrefix "put " (Text.unpack verb)) <> " this way") nothing) (shirks verb)
      -- CR 105.2, CR 205.2a.
      alike d = do
        (words_, trait) <- [(" that share a color", Trait.Color), (" that share a card type", Trait.CardType Nothing), (" that share all their card types", Trait.CardTypeSet)]
        verb <- Scope.participles d
        tense <- [" were ", " are "]
        let sharing f = Comparing.least 2 (Quantity.Count (Count.done d f) {Count.Type.aggregation = Aggregation.MostSharing trait})
            shared c = case c of
              Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> filter ((== c) . sharing) (Count.undone d n {Count.Type.aggregation = Aggregation.Members})
              _ -> []
            said = Grammar.before "two " (Grammar.after (Noun.filtered (Noun.phrase (kindOf d) Oracle.Filter.Plural)) (words_ <> tense <> Text.unpack verb <> " this way"))
        [Grammar.MkGrammar {Grammar.opens = Grammar.opens said, Grammar.parse = \s t -> fmap (\(f, after, rest) -> (sharing f, after, rest)) (Grammar.parse said s t), Grammar.render = \s c -> Foldable.concatMap (Grammar.render said s) (shared c)}]
      -- "It" is what the instruction was done to, if it was one thing, and is
      -- not the source.
      spoken c s
        | Condition.Type.Compares (Compares.MkCompares _ Comparison.Exactly _) <- c = Scope.heeding (asked c) s
        | otherwise =
        let one = take 1 (filter (Maybe.isJust . Scope.subject) (take 1 (asking_ c (Scope.wrought s) <> Scope.wrought s)))
            -- What is held is told from the rest by what was asked of it.
            held_ d = Scope.subject d == Just (Scope.done d)
            (kept_, others) = List.partition held_ one
         in (Scope.heeding (asked c) s) {Scope.antecedent = Foldable.concatMap (Foldable.toList . Scope.subject) others, Scope.sifted = Monad.guard (not (Foldable.null kept_)) *> counted_ c, Scope.gathered = Nothing, Scope.plural = False}
      counted_ c = case asked c of
        Quantity.Count n -> Just n
        _ -> Nothing
      asking_ c = filter (\d -> Scope.heeding (asked c) Scope.empty {Scope.unread = Set.singleton (Scope.done d)} == Scope.empty)
      asked c = case c of
        Condition.Type.Compares (Compares.MkCompares q _ _) -> q
        _ -> Quantity.Literal 0
      -- "If that artifact is put into a graveyard this way".
      same d = do
        slot <- foldMap pure (Scope.subject d)
        verb <- filter (/= Text.pack "died") (Scope.participles d)
        tense <- ["is", "was"]
        let any_ = Comparing.compares (Quantity.Count (Count.done d (Filter.And []))) Comparison.AtLeast 1
        [Grammar.partial (\x -> Monad.guard (x == slot) *> Just any_) (\c -> Monad.guard (c == any_) *> Just slot) (Grammar.after (Grammar.choice [Reference.that, Grammar.exactly Reference.self Target.selfSlot]) (" " <> tense <> " " <> Text.unpack verb <> " this way"))]
      whole s = Grammar.choice (Foldable.concatMap (\d -> agreeing d <> same d <> alike d <> doing_ s d <> placing d <> shirking d) (Scope.wrought s))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> fmap (\(c, after, rest) -> (c, spoken c after, rest)) (Grammar.parse (whole s) s t),
          Grammar.render = \s c -> fmap (fmap (spoken c)) (Grammar.render (whole s) s c)
        }

-- | "You don't draw", "you didn't put", of what is said to have been done.
shirks :: Text.Text -> [String]
shirks verb = do
  base <- foldMap pure (if Text.isPrefixOf (Text.pack "put ") verb then Just "put" else lookup (Text.unpack verb) (("drawn", "draw") : presents))
  fmap (\w -> "you " <> w <> " " <> base <> " ") ["don't", "didn't"]

-- | What someone did, by the word for its having been done to something.
pastOf :: String -> [String]
pastOf verb = Monad.guard (verb /= "drawn") *> [verb]

-- | "Each player who discarded a card this way" (CR 608.2c), of what each of
-- several was told to do or might have done.
doers :: Grammar PlayerRef.PlayerRef
doers =
  let ways s = do
        d <- Scope.wrought s
        Monad.guard (maybe False crowded (Scope.by d))
        verb <- fmap Text.unpack (Scope.participles d)
        past <- pastOf verb
        let holder = if Scope.carded d then Holder.Owner else Holder.Controller
            who = if verb == "drew" then PlayerRef.EachInSlot (Scope.done d) else PlayerRef.HoldersOfBound holder Hop.Itself (Scope.done d :| [])
            -- What each was told to do it to, or less.
            whole f = Foldable.all (\g -> Foldable.elem g (Scope.already d)) (Noun.conjuncts f)
            noun = Grammar.partial (\f -> Monad.guard (whole f) *> Just who) (\p -> Monad.guard (p == who) *> Just (Noun.conjunction (Scope.already d))) (Cost.articled (kindOf d))
        [Reference.noting (\_ after -> after {Scope.person = Nothing, Scope.unread = Set.delete (Scope.done d) (Scope.unread after)}) (Grammar.before ("each player who " <> past <> " ") (Grammar.after noun " this way"))]
      named s = Grammar.choice (ways s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each player who "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s p -> Grammar.render (named s) s p}

-- | Whether it is several players.
crowded :: PlayerRef.PlayerRef -> Bool
crowded who = case who of
  PlayerRef.InSlot _ -> False
  PlayerRef.HolderOfBound {} -> False
  _ -> who /= Reference.you

-- | "Each opponent who didn't discard a nonland card this way loses 3 life", given
-- what one of them does.
shirkers :: (PlayerRef.PlayerRef -> Grammar [Effect]) -> Grammar Effect
shirkers does =
  let slot = SlotName.MkSlotName (Text.pack "player")
      make d who f es =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.Players (PlayersWho.MkPlayersWho who (Just (Filter.Not (Filter.HoldsBoundAtLeast HoldsBound.MkHoldsBound {HoldsBound.atLeast = 1, HoldsBound.filter = f, HoldsBound.holder = if Scope.carded d then Holder.Owner else Holder.Controller, HoldsBound.reading = Scope.reading d, HoldsBound.slot = Scope.done d}))) Nothing),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = slot,
              ForEach.body = Seq.fromList es,
              ForEach.individually = False,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      match d who e = case e of
        Effect.ForEach x | ObjectRef.Players p <- ForEach.ref x, Just (Filter.Not (Filter.HoldsBoundAtLeast h)) <- PlayersWho.who p, es <- Foldable.toList (ForEach.body x), make d who (HoldsBound.filter h) es == e -> Just (HoldsBound.filter h, es)
        _ -> Nothing
      ways s = do
        d <- Scope.wrought s
        who <- foldMap pure (Scope.by d)
        noun <- case who of
          PlayerRef.Relative PlayerRelation.Opponent -> ["opponent"]
          PlayerRef.Relative PlayerRelation.AnyPlayer -> ["player"]
          _ -> []
        base <- Maybe.mapMaybe (\verb -> lookup (Text.unpack verb) presents) (Scope.participles d)
        let heeded after = after {Scope.unread = Set.delete (Scope.done d) (Scope.unread after)}
        [Grammar.partial (Just . uncurry (make d who)) (match d who) (Grammar.both (Reference.noting (const heeded) (Grammar.before ("each " <> noun <> " who didn't " <> base <> " ") (Grammar.after (Cost.articled (kindOf d)) " this way "))) (does (PlayerRef.InSlot slot)))]
      named s = Grammar.choice (ways s)
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s e -> Grammar.render (named s) s e}

kindOf :: Scope.Deed -> Noun.Kind
kindOf d = if Scope.carded d then Noun.Card else Noun.Permanent

-- | Who may be said to have done it, the verb for that, and whose each thing was
-- where others did it to theirs too: "you discard", "that player sacrifices".
actors :: Scope.Scope -> Scope.Deed -> Text.Text -> [(String, String, [Noun.Conjunct])]
actors s d verb =
  let mine = Filter.HeldBy (if Scope.carded d then Holder.Owner else Holder.Controller) (ControllerRelation.Related PlayerRelation.You)
      -- Only you follow an instruction that names no player.
      yours = Foldable.elem (Text.unpack verb) ["exiled", "destroyed"]
   in do
        base <- foldMap pure (lookup (Text.unpack verb) presents)
        case Scope.by d of
          Nothing -> Monad.guard yours *> [("you", base, [])]
          Just who
            | who == Reference.you -> [("you", base, [])]
            | who == PlayerRef.Relative PlayerRelation.AnyPlayer -> [("you", base, [mine])]
            | Foldable.elem who (foldMap (\slot -> [PlayerRef.InSlot slot, PlayerRef.EachInSlot slot]) (Scope.person s)) -> [("that player", base <> "s", []), ("they", base, [])]
            | otherwise -> []

-- | "A creature card put into a graveyard this way", "up to one land card
-- discarded this way": so many cards picked from among those an instruction moved,
-- by the grammar given of how many and of what.
taken :: Grammar (HowMany.HowMany, Noun.Conjunct) -> Grammar ObjectRef.ObjectRef
taken picks =
  let make d (n, f) = ObjectRef.ChosenCardFromAmong (Pile.amongst (Scope.done d) n (narrowed d f))
      match d r = case r of
        ObjectRef.ChosenCardFromAmong c -> filter ((== r) . make d) (fmap ((,) (ChosenCardFromAmong.count c)) (widened d (ChosenCardFromAmong.filter c)))
        _ -> []
   in moved make match (\_ words_ -> Grammar.after picks words_)

-- | "Each creature card milled this way", "all cards put into graveyards this
-- way", in the number given.
every :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
every number =
  let determiner = case number of
        Oracle.Filter.Singular -> "each "
        Oracle.Filter.Plural -> "all "
   in moved among amongst (\_ words_ -> Grammar.before determiner (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number)) words_))

-- | "If a creature card is put into a graveyard this way, return it", "if you
-- discard a land card this way, put it", in the last words given: every one there
-- is, which leaves nothing to do where there is none.
recovered :: String -> Grammar ObjectRef.ObjectRef
recovered final =
  let closing = " this way, " <> final
      asked d words_ = Grammar.choice (fmap (\tense -> Grammar.after (Cost.articled Noun.Card) (" " <> tense <> words_ <> ", " <> final)) ["is", "was"] <> active d)
      active d = do
        verb <- Scope.participles d
        ("you", base, []) <- actors Scope.empty d verb
        ending <- [Text.unpack verb, base]
        [Grammar.before ("you " <> ending <> " ") (Grammar.after (Cost.articled Noun.Card) closing)]
      -- What is offered in its place is offered only where there is one, which
      -- this does not ask.
      free g = g {Grammar.parse = \s t -> Monad.guard (not (Text.isInfixOf (Text.pack " unless ") (Text.takeWhile (/= '.') t))) *> Grammar.parse g s t}
   in free (Grammar.before "if " (moved among amongst asked))

among :: Scope.Deed -> Noun.Conjunct -> ObjectRef.ObjectRef
among d f = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = Scope.done d, EachCardFromAmong.filter = narrowed d f}

amongst :: Scope.Deed -> ObjectRef.ObjectRef -> [Noun.Conjunct]
amongst d r = case r of
  ObjectRef.EachCardFromAmong c -> filter ((== r) . among d) (widened d (EachCardFromAmong.filter c))
  _ -> []

-- | A description of what was done with what the words for that say besides, and
-- the descriptions one may be of.
narrowed :: Scope.Deed -> Noun.Conjunct -> Noun.Conjunct
narrowed d = Count.Type.filter . Count.done d

widened :: Scope.Deed -> Noun.Conjunct -> [Noun.Conjunct]
widened d f = Count.undone d (Count.done d (Filter.And [])) {Count.Type.filter = f}

-- | "Target creature card exiled this way".
exiledTarget :: Oracle.Filter.Number -> Grammar SlotName.SlotName
exiledTarget number =
  let ways s = do
        d <- filter (\d -> Scope.carded d && Foldable.elem (Text.pack "exiled") (Scope.participles d)) (Scope.wrought s)
        [Reference.noting (\_ after -> after {Scope.unread = Set.delete (Scope.done d) (Scope.unread after)}) (Reference.targetCardAway (Filter.IsBound (Scope.done d)) " exiled this way" number)]
      named s = Grammar.choice (ways s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s r -> Grammar.render (named s) s r}

-- | Cards an instruction before moved, by each of the words for having done so.
moved :: (Scope.Deed -> a -> ObjectRef.ObjectRef) -> (Scope.Deed -> ObjectRef.ObjectRef -> [a]) -> (Scope.Deed -> String -> Grammar a) -> Grammar ObjectRef.ObjectRef
moved make match worded =
  let ways s = do
        d <- filter Scope.carded (Scope.wrought s)
        verb <- Scope.participles d
        let g = worded d (" " <> Text.unpack verb <> " this way")
            heeded after = after {Scope.unread = Set.delete (Scope.done d) (Scope.unread after)}
        [Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = \s1 t -> fmap (\(a, after, rest) -> (make d a, heeded after, rest)) (Grammar.parse g s1 t), Grammar.render = \s1 r -> foldMap (fmap (fmap heeded) . Grammar.render g s1) (match d r)}]
      named s = Grammar.choice (ways s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s r -> Grammar.render (named s) s r}

-- | "You discard a nonland card this way", "one or more cards are milled this
-- way", after "when" (CR 603.12).
occurring :: Grammar Condition.Type.Condition
occurring =
  let some d = let kind = kindOf d in (Cost.articled kind, Grammar.before "one or more " (Noun.filtered (Noun.phrase kind Oracle.Filter.Plural)))
      asks d = Grammar.partial (\f -> Just (Comparing.compares (Quantity.Count (Count.done d f)) Comparison.AtLeast 1)) (const Nothing)
      -- Each wording of it, and whether it is of one.
      ways :: Scope.Deed -> [(Bool, Grammar Noun.Conjunct)]
      ways d = do
        verb <- fmap Text.unpack (Scope.participles d)
        let (one, many) = some d
        [(True, Grammar.after one (" is " <> verb <> " this way")), (False, Grammar.after many (" are " <> verb <> " this way"))]
          <> foldMap (\now -> [(True, Grammar.before ("you " <> now <> " ") (Grammar.after one " this way")), (False, Grammar.before ("you " <> now <> " ") (Grammar.after many " this way"))]) (lookup verb (("revealed", "reveal") : presents))
          -- "You put one or more Equipment onto the battlefield this way".
          <> foldMap (\place -> Monad.guard (Scope.by d == Just Reference.you) *> [(True, Grammar.before "you put " (Grammar.after one (" " <> place <> " this way"))), (False, Grammar.before "you put " (Grammar.after many (" " <> place <> " this way")))]) (List.stripPrefix "put " verb)
      worded (d, (single, g)) =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens g,
            Grammar.parse = \s t -> fmap (\(c, after, rest) -> (c, named d single c after, rest)) (Grammar.parse (asks d g) s t),
            Grammar.render = \s c -> case c of
              Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal 1)) -> do
                f <- Count.undone d n
                fmap (fmap (named d single c)) (Grammar.render g s f)
              _ -> []
          }
      -- "That card" is the one, and "that many" how many there were.
      named d single c s =
        let q = case c of
              Condition.Type.Compares (Compares.MkCompares x _ _) -> x
              _ -> Quantity.Literal 0
            heeded = Scope.heeding q s
            called = Text.pack "that card" : fmap (\verb -> Text.pack "the " <> verb <> Text.pack " card") (Scope.participles d)
            -- One of the cards revealed, however many they were.
            sifting =
              heeded {Scope.antecedent = [], Scope.gathered = Nothing, Scope.plural = not single, Scope.much = Just q, Scope.pile = fmap (\p -> p {Scope.sought = Nothing}) (Scope.pile heeded), Scope.sifted = case q of Quantity.Count n -> Just n; _ -> Nothing}
         in if Foldable.elem d (revealed s)
              then sifting
              else
                if single
                  then heeded {Scope.antecedent = [Scope.done d], Scope.called = if Scope.carded d then [Text.pack "card"] else fmap Text.pack ["creature", "permanent"], Scope.worded = [(called, Scope.done d)], Scope.gathered = Nothing, Scope.plural = False}
                  else if Scope.carded d then heeded {Scope.antecedent = [], Scope.much = Just q} else heeded {Scope.antecedent = [Scope.done d], Scope.gathered = Nothing, Scope.plural = True, Scope.much = Just q}
      revealed s = foldMap (\p -> Monad.guard (Scope.act p == Scope.Revealed) *> [(doing ["revealed"] BoundReading.AsBound Noun.Card []) {Scope.done = Scope.cards p, Scope.by = Just Reference.you}]) (Scope.pile s)
      -- CR 701.23a, whether or not anything was found.
      searched s = do
        ((one, _), q) <- Scope.tallies s
        Monad.guard (one == Text.pack "library searched")
        [Reference.noting (\_ after -> (Scope.heeding q after) {Scope.antecedent = []}) (Grammar.exactly "you search your library this way" (Comparing.compares q Comparison.AtLeast 1))]
      -- Any number, of which only how many is known.
      tallied s = do
        ((_, many), q) <- Scope.tallies s
        let (noun, verb) = Text.breakOnEnd (Text.pack " ") many
        now <- foldMap pure (lookup (Text.unpack verb) presents)
        [Reference.noting (\_ after -> (Scope.heeding q after) {Scope.antecedent = [], Scope.much = Just q}) (Grammar.exactly ("you " <> now <> " one or more " <> Text.unpack noun <> "this way") (Comparing.compares q Comparison.AtLeast 1))]
      whole s = Grammar.choice (fmap worded (Foldable.concatMap (\d -> fmap ((,) d) (ways d)) (Scope.wrought s <> revealed s)) <> tallied s <> searched s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you ", "a ", "an ", "one "], Grammar.parse = \s t -> Grammar.parse (whole s) s t, Grammar.render = \s c -> Grammar.render (whole s) s c}

-- | What is done, by the word for its having been.
presents :: [(String, String)]
presents = [("destroyed", "destroy"), ("discarded", "discard"), ("exiled", "exile"), ("sacrificed", "sacrifice")]

-- | "For each creature destroyed this way, its controller creates a 1/1 white
-- Spirit creature token": the same for each, "it" being the one (CR 608.2f).
severally :: Grammar [Effect] -> Grammar Effect
severally g =
  let eachSlot = SlotName.MkSlotName (Text.pack "each")
      -- A permanent that moved is another object by now, with no controller (CR
      -- 400.7).
      loops s = filter (\d -> Scope.reading d == BoundReading.AsBound && not (Scope.carded d)) (Scope.wrought s)
      loop each slot es =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.InSlot slot,
              ForEach.members = LoopMembers.Every,
              ForEach.slot = each,
              ForEach.body = Seq.fromList es,
              ForEach.individually = Foldable.any inTurn es,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      -- CR 608.2f: what cannot be done for each at once.
      inTurn e = case e of
        Effect.Draw _ -> True
        Effect.Mill _ -> True
        _ -> False
      inside each s = s {Scope.antecedent = [each], Scope.befallen = [], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.unread = Set.insert each (Scope.unread s)}
      outside s after = after {Scope.antecedent = Scope.antecedent s, Scope.called = Scope.called s, Scope.gathered = Scope.gathered s, Scope.plural = Scope.plural s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["for each "],
          Grammar.parse = \s t -> do
            d <- Attempt.each (loops s)
            ((), s1, t1) <- Grammar.parse (foreach d) s t
            (es, after, rest) <- Grammar.parse g (inside eachSlot s1) t1
            Monad.guard (Set.notMember eachSlot (Scope.unread after))
            pure (loop eachSlot (Scope.done d) es, outside s1 after, rest),
          Grammar.render = \s e -> case e of
            Effect.ForEach f -> do
              d <- loops s
              Monad.guard (loop (ForEach.slot f) (Scope.done d) (Foldable.toList (ForEach.body f)) == e)
              (t1, s1) <- Grammar.render (foreach d) s ()
              (t2, after) <- Grammar.render g (inside (ForEach.slot f) s1) (Foldable.toList (ForEach.body f))
              pure (t1 <> t2, outside s1 after)
            _ -> []
        }

-- | "For each land destroyed this way, ~ deals 1 damage to that land's controller
-- unless they pay {2}", paid for each apart (CR 118.12a), given how that is said.
pricedly :: Grammar (Clause.Clause Card.Card Ability) -> Grammar Effect
pricedly g =
  let slot = SlotName.MkSlotName (Text.pack "each")
      loops s = filter (\d -> Scope.reading d == BoundReading.AsBound && not (Scope.carded d)) (Scope.wrought s)
      plain es gate =
        Clause.MkClause
          { Clause.ifTaken = Nothing,
            Clause.condition = Nothing,
            Clause.orElse = Nothing,
            Clause.optionality = Optionality.Mandatory,
            Clause.payGate = gate,
            Clause.simultaneous = False,
            Clause.effects = es
          }
      loop done_ c =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.InSlot done_,
              ForEach.members = LoopMembers.Every,
              ForEach.slot = slot,
              ForEach.body = Clause.effects c,
              ForEach.individually = False,
              ForEach.payGate = Clause.payGate c,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      inside s = s {Scope.antecedent = [slot], Scope.befallen = [], Scope.called = fmap Text.pack ["land", "creature", "permanent"], Scope.gathered = Nothing, Scope.plural = False, Scope.person = Nothing, Scope.unread = Set.insert slot (Scope.unread s)}
   in Reference.forgetting . Grammar.mentioning " unless " $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["for each "],
            Grammar.parse = \s t -> do
              d <- Attempt.each (loops s)
              ((), s1, t1) <- Grammar.parse (foreach d) s t
              (c, after, rest) <- Grammar.parse g (inside s1) t1
              Monad.guard (Set.notMember slot (Scope.unread after))
              pure (loop (Scope.done d) c, after, rest),
            Grammar.render = \s e -> case e of
              Effect.ForEach f | Maybe.isJust (ForEach.payGate f) -> do
                d <- loops s
                let c = plain (ForEach.body f) (ForEach.payGate f)
                Monad.guard (loop (Scope.done d) c == e)
                (t1, s1) <- Grammar.render (foreach d) s ()
                (t2, after) <- Grammar.render g (inside s1) c
                pure (t1 <> t2, after)
              _ -> []
          }

-- | "For each land destroyed this way, its controller may search their library for a
-- basic land card and put it onto the battlefield", of whom each who does looks for
-- as many as they controlled (CR 608.2h), given how a search by those who may is
-- said.
regrown :: Grammar Effect -> Grammar (Clause.Clause Card.Card Ability)
regrown search =
  let each d = Quantity.Count (Count.done d (Filter.HeldByRecipient Holder.Controller)) {Count.Type.scope = Scope.Type.OverBound BoundReading.BeforeMove (Scope.done d)}
      make d e = case e of
        Effect.Search x
          | Search.quantity x == Just (Quantity.Literal 1) ->
              Just
                Clause.MkClause
                  { Clause.ifTaken = Nothing,
                    Clause.condition = Nothing,
                    Clause.orElse = Nothing,
                    Clause.optionality = Optionality.Optional (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (Scope.done d :| [])) MayPass.AllSeatsFirst,
                    Clause.payGate = Nothing,
                    Clause.simultaneous = False,
                    Clause.effects = Seq.singleton (Effect.Search x {Search.quantity = Just (each d)})
                  }
        _ -> Nothing
      match c = case Foldable.toList (Clause.effects c) of
        [Effect.Search x] -> Just (Effect.Search x {Search.quantity = Just (Quantity.Literal 1)})
        _ -> Nothing
      ways s = do
        d <- filter (\d -> not (Scope.carded d) && Maybe.isNothing (Scope.subject d)) (Scope.wrought s)
        [Grammar.partial (make d . snd) (\c -> Monad.mfilter ((== Just c) . make d . snd) (fmap ((,) ()) (match c))) (Grammar.both (Grammar.after (foreach d) "its controller may ") search)]
      named s = Grammar.choice (ways s)
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["for each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}

-- | "For each creature destroyed this way, ", all that was done, by any word for
-- it.
foreach :: Scope.Deed -> Grammar ()
foreach d =
  let whole = Count.done d (Filter.And [])
      -- Every Plains is a land (CR 205.3i).
      landed = Foldable.any (\f -> Foldable.elem f (Scope.already d)) (fmap Filter.HasSubtype [Subtype.Plains, Subtype.Island, Subtype.Swamp, Subtype.Mountain, Subtype.Forest])
      lands = Count.done d (Filter.HasCardType CardType.Land)
      said = if landed then lands else whole
   in Grammar.partial (\n -> Monad.guard (n == whole || (landed && n == lands)) *> Just ()) (\() -> Just said) (Grammar.before "for each " (Grammar.after (Count.wrought Oracle.Filter.Singular) ", "))

-- | "Choose a nonland card exiled this way. You may cast that card for as long as it
-- remains exiled", of the one picked as this happens (CR 608.2d).
singled :: Grammar [Effect] -> Grammar Effect
singled g =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      make (ref, es) =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ref,
              ForEach.members = LoopMembers.Every,
              ForEach.slot = slot,
              ForEach.body = Seq.fromList es,
              ForEach.individually = False,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      match e = case e of
        Effect.ForEach f | ObjectRef.ChosenCardFromAmong _ <- ForEach.ref f, x <- (ForEach.ref f, Foldable.toList (ForEach.body f)), make x == e -> Just x
        _ -> Nothing
      pick = Grammar.both (Grammar.exactly "" HowMany.one) (Cost.articled Noun.Card)
      named s = s {Scope.antecedent = [slot], Scope.befallen = [], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = False, Scope.exiled = Just (slot, False), Scope.filled = Set.insert slot (Scope.filled s), Scope.unread = Set.insert slot (Scope.unread s)}
   in Reference.forgetting . Grammar.embed make match . Grammar.mentioning " this way. " $
        Grammar.both (Reference.noting (const named) (Grammar.before "choose " (Grammar.after (taken pick) ". "))) g

-- | "For each creature exiled this way, its controller draws a card", of those of
-- a description: one instruction to each player to draw as many as they
-- controlled (CR 121.2a), as
-- data/scenarios/martyrs-cry-s-draws-are-one-instruction-alms-collector-replaces
-- has it.
drawn :: Grammar Effect
drawn =
  let make d = Effect.Draw Draw.MkDraw {Draw.player = PlayerRef.Relative PlayerRelation.AnyPlayer, Draw.quantity = Quantity.Count (Count.done d (Filter.HeldByRecipient Holder.Controller)), Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}
      named s = Grammar.choice (fmap (\d -> Grammar.partial (\() -> Just (make d)) (\e -> Monad.guard (e == make d)) (Grammar.after (foreach d) "its controller draws a card")) (filter (\d -> Scope.reading d == BoundReading.BeforeMove && Maybe.isNothing (Scope.subject d)) (Scope.wrought s)))
   in Reference.forgetting Grammar.MkGrammar {Grammar.opens = Grammar.starting ["for each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s e -> Grammar.render (named s) s e}

-- | "For each of those creatures, create a token that's a copy of it": the same
-- for each of several objects named already, or targeted here (CR 608.2f). Copies
-- of all of them are one instruction, and so are counters of a kind chosen for
-- each, which leaves no order to ask for.
apiece :: Grammar [Effect] -> Grammar Effect
apiece g =
  let eachSlot = SlotName.MkSlotName (Text.pack "each")
      several_ = Grammar.choice (fmap Reference.pronouns ["them", "those creatures", "those permanents", "those tokens"] <> [Reference.thoseTokens, Reference.targetPermanent Oracle.Filter.Plural])
      -- "For each creature chosen this way", of the one target or, by overload,
      -- each (CR 702.96a).
      targeted =
        let named s = case Scope.targeted s of
              [slot] -> Grammar.choice (fmap (\w -> Grammar.exactly (w <> " chosen this way") slot) ["creature", "permanent"])
              _ -> Grammar.choice []
         in Reference.noting Reference.reading Grammar.MkGrammar {Grammar.opens = Grammar.starting ["creature", "permanent"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
      overloaded = Grammar.embed ObjectRef.EachMatching (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Grammar.before "choose each " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)) ". for each creature chosen this way, "))
      opened = Grammar.choice [Reference.inSlot (Grammar.before "for each " (Grammar.after (Grammar.choice [Grammar.before "of " several_, whereOverloaded targeted]) ", ")), Scope.rarely overloaded]
      -- Overload is why it is said so.
      whereOverloaded named = named {Grammar.render = \s a -> Monad.guard (Scope.overloaded s || Maybe.isJust (Scope.wanted s)) *> Grammar.render named s a}
      loop each ref es =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ref,
              ForEach.members = LoopMembers.Every,
              ForEach.slot = each,
              ForEach.body = Seq.fromList es,
              ForEach.individually = False,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      together each ref es = case es of
        [Effect.CreateCopy c]
          | CreateCopy.original c == CopyOriginal.OfObject (ObjectRef.InSlot each),
            Foldable.elem (CreateCopy.quantity c) [Quantity.Literal 1, Quantity.InSlot Target.xSlot],
            Maybe.isNothing (EntryRiders.attachedTo (CreateCopy.riders c)) ->
              Effect.CreateCopy c {CreateCopy.original = CopyOriginal.OfObject ref}
        [Effect.PutCounters p]
          | PutCounters.ref p == ObjectRef.InSlot each, not (Foldable.null (PutCounters.alternatives p)) -> Effect.PutCounters p {PutCounters.ref = ref}
        _ -> loop each ref es
      apart e = case e of
        Effect.ForEach f | loop (ForEach.slot f) (ForEach.ref f) (Foldable.toList (ForEach.body f)) == e -> Just (ForEach.slot f, ForEach.ref f, Foldable.toList (ForEach.body f))
        Effect.CreateCopy c | CopyOriginal.OfObject ref <- CreateCopy.original c -> Just (eachSlot, ref, [Effect.CreateCopy c {CreateCopy.original = CopyOriginal.OfObject (ObjectRef.InSlot eachSlot)}])
        Effect.PutCounters p -> Just (eachSlot, PutCounters.ref p, [Effect.PutCounters p {PutCounters.ref = ObjectRef.InSlot eachSlot}])
        _ -> Nothing
      -- What was made for each is several.
      heaped s = if Scope.called s == [Text.pack "token"] then s {Scope.plural = True} else s
      inside each s = s {Scope.antecedent = [each], Scope.befallen = [], Scope.called = fmap Text.pack ["creature", "permanent", "token"], Scope.gathered = Nothing, Scope.plural = False, Scope.unread = Set.insert each (Scope.unread s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens opened,
          Grammar.parse = \s t -> do
            (ref, s1, t1) <- Grammar.parse opened s t
            (es, after, rest) <- Grammar.parse g (inside eachSlot s1) t1
            Monad.guard (Set.notMember eachSlot (Scope.unread after))
            pure (together eachSlot ref es, heaped after, rest),
          Grammar.render = \s e -> do
            (each, ref, es) <- Foldable.toList (apart e)
            Monad.guard (together each ref es == e)
            (t1, s1) <- Grammar.render opened s ref
            (t2, after) <- Grammar.render g (inside each s1) es
            pure (t1 <> t2, heaped after)
        }
