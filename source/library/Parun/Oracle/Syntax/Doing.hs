{-# LANGUAGE Safe #-}

-- | What an instruction did "this way", which later words ask the number of or
-- whether there was any: "for each creature destroyed this way", "if a land card
-- was milled this way" (CR 608.2c).
module Parun.Oracle.Syntax.Doing where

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
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Zone as Zone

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
     in case Destroy.permanents d of
          Nothing -> [destroyed Nothing, died Nothing]
          Just (DestroyedPermanents.Destroyed slot) -> [destroyed (Just slot)]
          Just (DestroyedPermanents.Died slot) -> [died (Just slot)]
  Effect.MoveToZone m
    | Just carded <- cards (MoveToZone.zone m) s (MoveToZone.ref m),
      Just verb <- lookup (MoveToZone.zone m) ([(Zone.Exile, "exiled"), (Zone.Hand, "returned")] <> (Monad.guard (several (MoveToZone.ref m)) *> [(Zone.Battlefield, "returned")])) ->
        -- What was a permanent is asked as it last was there (CR 608.2h).
        let (reading, kind) = if carded then (BoundReading.AsBound, Noun.Card) else (BoundReading.BeforeMove, Noun.Permanent)
         in [MkHold (MoveToZone.slot m) (\slot -> Effect.MoveToZone m {MoveToZone.slot = slot}) (doing (verb : (Monad.guard (MoveToZone.zone m == Zone.Exile) *> ["put into exile"])) reading kind (described s (MoveToZone.ref m)))]
  Effect.Mill m
    | Maybe.isNothing (Mill.tally m) ->
        let hold = MkHold (Mill.slot m) (\slot -> Effect.Mill m {Mill.slot = slot})
            milled = doing ["milled"] BoundReading.AsBound Noun.Card []
            whose = case Mill.player m of
              p | p == Reference.you -> "your"
              PlayerRef.Relative _ -> "a"
              _ -> "their"
         in [hold milled, hold milled {Scope.participles = [Text.pack ("put into " <> whose <> " graveyard")], Scope.besides = [Filter.IsInZone Zone.Graveyard]}]
  Effect.Discard (Discard.Counted c) -> [MkHold (CountedDiscard.discarded c) (\slot -> Effect.Discard (Discard.Counted c {CountedDiscard.discarded = slot})) (doing ["discarded"] BoundReading.AsBound Noun.Card [])]
  Effect.Discard (Discard.These c) -> [MkHold (TheseDiscard.discarded c) (\slot -> Effect.Discard (Discard.These c {TheseDiscard.discarded = slot})) (doing ["discarded"] BoundReading.AsBound Noun.Card [])]
  Effect.Draw d -> [MkHold (Draw.counted d) (\slot -> Effect.Draw d {Draw.counted = slot}) (doing ["drawn"] BoundReading.AsBound Noun.Card [])]
  Effect.PlayerSacrifices x -> [MkHold (PlayerSacrifices.permanents x) (\slot -> Effect.PlayerSacrifices x {PlayerSacrifices.permanents = slot}) (doing ["sacrificed"] BoundReading.AsBound Noun.Permanent (Noun.conjuncts (PlayerSacrifices.filter x)))]
  _ -> []

doing :: [String] -> BoundReading.BoundReading -> Noun.Kind -> [Noun.Conjunct] -> Scope.Deed
doing verbs reading kind base = Scope.MkDeed {Scope.participles = fmap Text.pack verbs, Scope.reading = reading, Scope.carded = kind == Noun.Card, Scope.already = base, Scope.besides = [], Scope.subject = Nothing, Scope.done = SlotName.MkSlotName Text.empty}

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
        Effect.Mill m -> single (Mill.player m) (Mill.quantity m) card
        _ -> Nothing

-- | An instruction that holds what it did where later words ask.
kept :: Grammar Effect -> Grammar Effect
kept g =
  let named slot h s = s {Scope.deeds = (deed h) {Scope.done = slot} : Scope.deeds s, Scope.filled = Set.insert slot (Scope.filled s)}
      -- Who could not discard is asked of what was (CR 101.3).
      unable rest h = Foldable.elem (Text.pack "discarded") (Scope.participles (deed h)) && Foldable.any (\w -> Text.isInfixOf (Text.pack w) rest) ["opponent who can't", "opponents who can't"]
      -- "When you discard a card this way".
      watched rest h = Foldable.any (\verb -> Foldable.any (\now -> Text.isInfixOf (Text.pack " this way") (snd (Text.breakOn (Text.pack ("when you " <> now <> " ")) rest))) (lookup (Text.unpack verb) presents)) (Scope.participles (deed h))
      asked rest h = unable rest h || watched rest h || Foldable.any (\verb -> Text.isInfixOf (verb <> Text.pack " this way") (if Scope.carded (deed h) then rest else Text.replace partings Text.empty rest)) (Scope.participles (deed h))
      -- "Sacrifice a creature. You gain life equal to that creature's toughness":
      -- the one thing it was done to, which is then the object named last.
      done h w = fmap (\verb -> Text.pack "the " <> verb <> Text.pack " " <> w) (Scope.participles (deed h))
      spoken h w = (Text.pack "that " <> w) : done h w
      pointed slot h nouns s = (named slot h s) {Scope.antecedent = [slot], Scope.called = nouns, Scope.worded = [(Foldable.concatMap (done h) nouns, slot)], Scope.gathered = Nothing, Scope.plural = False}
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
                  let final = pointed slot h nouns after
                  [(e, after, rest), (holding h (Just slot), final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
                one h = case held h of
                  Just slot -> [(e, named slot h after, rest)]
                  Nothing -> do
                    slot <- fresh after h
                    let final = named slot h after
                    [(holding h (Just slot), final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            case Foldable.concatMap one (filter (asked rest) (holds after e)) of
              [] -> Attempt.each (if Foldable.null aimed then [(e, after, rest)] else aimed)
              found -> Attempt.each found,
          Grammar.render = \s e -> do
            let bare = Foldable.foldr (\h _ -> holding h Nothing) e (filter (Maybe.isJust . held) (holds s e))
            (t, after) <- ListUtils.nubOrd (Grammar.render g s e <> Grammar.render g s bare)
            let told = Foldable.foldr (\h final -> Foldable.foldr (\slot -> named slot h) final (held h)) after (holds after e)
                singly = do
                  nouns <- foldMap pure (sole e)
                  h <- take 1 (holds after e)
                  slot <- foldMap pure (held h)
                  [pointed slot h nouns after]
            fmap ((,) t) (told : singly)
        }

-- | The words 'parting' reads.
partings :: Text.Text
partings = Text.pack " exiled this way, its controller"

-- | Targets exiled, each of whose controllers the words after ask: "for each
-- creature exiled this way, its controller ...". They are held from before they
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
                  target <- foldMap pure (subject (MoveToZone.ref m))
                  Monad.guard (cards Zone.Exile after (MoveToZone.ref m) == Just False && Foldable.elem target (Scope.targeted after) && Set.notMember slot (Scope.filled after))
                  [([bound (MoveToZone.ref m), Effect.MoveToZone m {MoveToZone.ref = ObjectRef.InSlot slot}], let final = named (MoveToZone.ref m) after in final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each (if Text.isInfixOf partings rest then loosed else [(es, after, rest)]),
          Grammar.render = \s es -> case es of
            [Effect.BindObjects b, e]
              | Just m <- exiles e,
                MoveToZone.ref m == ObjectRef.InSlot slot,
                bound (BindObjects.objects b) == Effect.BindObjects b ->
                  fmap (fmap (named (BindObjects.objects b))) (Grammar.render g s [Effect.MoveToZone m {MoveToZone.ref = BindObjects.objects b}])
            _ -> Grammar.render g s es
        }

-- | "If a land card was milled this way", "if two or more creatures are
-- destroyed this way".
happened :: Grammar Condition.Type.Condition
happened =
  let agreeing d =
        let kind = if Scope.carded d then Noun.Card else Noun.Permanent
            -- CR 700.4.
            dying verb = verb == Text.pack "died"
            way tense verb = " " <> (if dying verb then "" else tense <> " ") <> Text.unpack verb <> " this way"
            one ((_, k), _) = k == 1
            counted ((comparison, k), f) = Comparing.compares (Quantity.Count (Count.done d f)) comparison k
            uncounted c = case c of
              Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> fmap ((,) (comparison, k)) (Count.undone d n)
              _ -> []
         in do
              verb <- Scope.participles d
              (tense, number) <- if dying verb then [("", True), ("", False)] else [("was", True), ("is", True), ("were", False), ("are", False)]
              let said = Grammar.admitting (const ((== number) . one)) (Grammar.closed (Comparing.anySome kind) (way tense verb))
              [Grammar.MkGrammar {Grammar.opens = Grammar.opens said, Grammar.parse = \s t -> fmap (\(x, after, rest) -> (counted x, after, rest)) (Grammar.parse said s t), Grammar.render = \s c -> Foldable.concatMap (Grammar.render said s) (uncounted c)}]
      -- "It" is what the instruction was done to, if it was one thing, and is
      -- not the source.
      spoken c s = (Scope.heeding (asked c) s) {Scope.antecedent = Foldable.concatMap (Foldable.toList . Scope.subject) (take 1 (Scope.wrought s)), Scope.gathered = Nothing, Scope.plural = False}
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
      whole s = Grammar.choice (Foldable.concatMap (\d -> agreeing d <> same d) (Scope.wrought s))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> fmap (\(c, after, rest) -> (c, spoken c after, rest)) (Grammar.parse (whole s) s t),
          Grammar.render = \s c -> fmap (fmap (spoken c)) (Grammar.render (whole s) s c)
        }

-- | "You discard a nonland card this way", "one or more cards are milled this
-- way", after "when" (CR 603.12).
occurring :: Grammar Condition.Type.Condition
occurring =
  let some d = let kind = if Scope.carded d then Noun.Card else Noun.Permanent in (Cost.articled kind, Grammar.before "one or more " (Noun.filtered (Noun.phrase kind Oracle.Filter.Plural)))
      asks d = Grammar.partial (\f -> Just (Comparing.compares (Quantity.Count (Count.done d f)) Comparison.AtLeast 1)) (const Nothing)
      -- Each wording of it, and whether it is of one.
      ways :: Scope.Deed -> [(Bool, Grammar Noun.Conjunct)]
      ways d = do
        verb <- fmap Text.unpack (Scope.participles d)
        let (one, many) = some d
        [(True, Grammar.after one (" is " <> verb <> " this way")), (False, Grammar.after many (" are " <> verb <> " this way"))]
          <> foldMap (\now -> [(True, Grammar.before ("you " <> now <> " ") (Grammar.after one " this way")), (False, Grammar.before ("you " <> now <> " ") (Grammar.after many " this way"))]) (lookup verb presents)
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
         in if single
              then heeded {Scope.antecedent = [Scope.done d], Scope.called = [Text.pack "card"], Scope.worded = [(called, Scope.done d)], Scope.gathered = Nothing, Scope.plural = False}
              else heeded {Scope.antecedent = [], Scope.much = Just q}
      -- Any number, of which only how many is known.
      tallied s = do
        ((_, many), q) <- Scope.tallies s
        let (noun, verb) = Text.breakOnEnd (Text.pack " ") many
        now <- foldMap pure (lookup (Text.unpack verb) presents)
        [Reference.noting (\_ after -> (Scope.heeding q after) {Scope.antecedent = [], Scope.much = Just q}) (Grammar.exactly ("you " <> now <> " one or more " <> Text.unpack noun <> "this way") (Comparing.compares q Comparison.AtLeast 1))]
      whole s = Grammar.choice (fmap worded (Foldable.concatMap (\d -> fmap ((,) d) (ways d)) (Scope.wrought s)) <> tallied s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you ", "a ", "one "], Grammar.parse = \s t -> Grammar.parse (whole s) s t, Grammar.render = \s c -> Grammar.render (whole s) s c}

-- | What is done, by the word for its having been.
presents :: [(String, String)]
presents = [("discarded", "discard"), ("exiled", "exile"), ("sacrificed", "sacrifice")]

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
      -- All that was done, by any word for it.
      noun d = Grammar.partial (\n -> Monad.guard (n == Count.done d (Filter.And [])) *> Just ()) (\() -> Just (Count.done d (Filter.And []))) (Grammar.before "for each " (Grammar.after (Count.wrought Oracle.Filter.Singular) ", "))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["for each "],
          Grammar.parse = \s t -> do
            d <- Attempt.each (loops s)
            ((), s1, t1) <- Grammar.parse (noun d) s t
            (es, after, rest) <- Grammar.parse g (inside eachSlot s1) t1
            Monad.guard (Set.notMember eachSlot (Scope.unread after))
            pure (loop eachSlot (Scope.done d) es, outside s1 after, rest),
          Grammar.render = \s e -> case e of
            Effect.ForEach f -> do
              d <- loops s
              Monad.guard (loop (ForEach.slot f) (Scope.done d) (Foldable.toList (ForEach.body f)) == e)
              (t1, s1) <- Grammar.render (noun d) s ()
              (t2, after) <- Grammar.render g (inside (ForEach.slot f) s1) (Foldable.toList (ForEach.body f))
              pure (t1 <> t2, outside s1 after)
            _ -> []
        }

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
      opened = Grammar.choice [Reference.inSlot (Grammar.before "for each " (Grammar.after (Grammar.choice [Grammar.before "of " several_, Scope.rarely targeted]) ", ")), Scope.rarely overloaded]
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
