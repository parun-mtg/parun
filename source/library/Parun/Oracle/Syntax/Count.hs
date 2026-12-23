{-# LANGUAGE Safe #-}

-- Numbers an instruction reads off the game (CR 608.2h): "the number of
-- creatures you control", "for each card in your hand", "its power".
module Parun.Oracle.Syntax.Count where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Times as Times
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Count = Count.Count Quantity.Quantity

-- | The members of a zone that a filter admits.
members :: Zone.Zone -> PlayerRef.PlayerRef -> Noun.Conjunct -> Count
members zone whose f = Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone zone whose), Count.filter = f, Count.aggregation = Aggregation.Members}

anyone :: PlayerRef.PlayerRef
anyone = PlayerRef.Relative PlayerRelation.AnyPlayer

-- | Where the objects of a description are, or whose, after its noun.
data Place
  = -- | The description says so itself.
    Within
  | OnTheBattlefield
  | -- | Whoever these say.
    Held Noun.Conjunct
  | -- | Held by a player as the turn began.
    Began SlotName.SlotName
  | -- | "Creature you control other than ~".
    Beside
  deriving (Eq, Show)

-- | Objects as a count names them: "creatures you control", "cards in your
-- hand", "attacking creature".
objects :: Oracle.Filter.Number -> Grammar Count
objects number =
  let phrase = Noun.phrase Noun.Permanent number
      described = Grammar.choice ([Grammar.before "other " (Reference.other phrase), phrase] <> (Monad.guard (number == Oracle.Filter.Singular) *> [Grammar.heard Noun.together]))
      placed :: [Noun.Conjunct] -> Bool
      placed = Foldable.any (\g -> Noun.isHeld g || Foldable.elem g [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
      other = Filter.Not Filter.IsSource
      make (fs, at) = case at of
        Within -> Monad.guard (placed fs) *> Just (standing fs)
        OnTheBattlefield -> Monad.guard (not (placed fs)) *> Just (standing fs)
        Held f -> Just (standing (fs <> [f]))
        Began slot -> Just (standing (fs <> [holding slot])) {Count.scope = Scope.Type.AsTurnBegan (InZone.MkInZone Zone.Battlefield anyone)}
        Beside -> Just (standing (other : fs))
      standing = members Zone.Battlefield anyone . Noun.conjunction
      holding = Filter.HeldByBound Holder.Controller
      -- Every way of dividing a count's filter between the two.
      divided c =
        let fs = Noun.conjuncts (Count.filter c)
            held = do
              (rest, final) <- foldMap pure (List.unsnoc fs)
              case final of
                Filter.HeldByBound Holder.Controller slot -> [(rest, Held final), (rest, Began slot)]
                Filter.HeldByRecipient Holder.Controller -> [(rest, Held final)]
                Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen) -> [(rest, Held final)]
                _ -> []
         in filter ((== Just c) . make) ([(fs, Within), (fs, OnTheBattlefield)] <> held <> (Monad.guard (Foldable.elem other fs) *> [(List.delete other fs, Beside)]))
      permanents =
        let g = Grammar.both described place
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) g),
                Grammar.render = \s c -> Foldable.concatMap (Grammar.render g s) (divided c)
              }
   in Grammar.choice
        [ permanents,
          -- "Creatures on the battlefield with flying".
          Grammar.heard (Grammar.partial (Just . standing . uncurry (<>)) (const Nothing) (Grammar.both (Grammar.after phrase " on the battlefield") (Noun.qualifiers Noun.Permanent number))),
          Grammar.embed (\(f, (zone, whose)) -> members zone whose f) (\c -> case Count.scope c of Scope.Type.InZone z -> Just (Count.filter c, (InZone.zone z, InZone.player z)); _ -> Nothing) (Grammar.both (Noun.filtered (Noun.phrase Noun.Card number)) pile)
        ]

place :: Grammar Place
place =
  let -- Whoever the instruction is applied to.
      recipient = Filter.HeldByRecipient Holder.Controller
      bound = Grammar.embed (Held . Filter.HeldByBound Holder.Controller) (\p -> case p of Held (Filter.HeldByBound Holder.Controller slot) -> Just slot; _ -> Nothing)
      -- Whom "that player" is after "the chosen player" (CR 607.2d).
      chosen = Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen)
      ofChosen s = Scope.whom s == Just Reference.chosenPlayer
      -- A player an event befell is no recipient, but the one it named.
      befallen s = Scope.person s == Just Trigger.thatPlayer
   in Grammar.choice
        [ bound (Grammar.before " " (Grammar.after Reference.targetPlayer " controls")),
          bound (Grammar.before " " (Grammar.after Reference.thatPlayer " controls")),
          bound (Grammar.admitting (\s _ -> befallen s) (Grammar.before " " (Reference.they "they control"))),
          Grammar.admitting (\s _ -> not (befallen s) && not (ofChosen s)) (Grammar.exactly " they control" (Held recipient)),
          Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && not (ofChosen s)) (Grammar.exactly " that player controls" (Held recipient)),
          Grammar.admitting (\s _ -> ofChosen s) (Grammar.choice [Grammar.exactly " that player controls" (Held chosen), Grammar.exactly " they control" (Held chosen)]),
          Grammar.embed Began (\p -> case p of Began slot -> Just slot; _ -> Nothing) (Grammar.before " " (Reference.they "they controlled at the beginning of this turn")),
          Grammar.exactly " on the battlefield" OnTheBattlefield,
          Grammar.exactly (" other than " <> Reference.self) Beside,
          Grammar.exactly "" Within
        ]

-- | A player's hand or graveyard, after "cards".
pile :: Grammar (Zone.Zone, PlayerRef.PlayerRef)
pile =
  let zones :: Grammar Zone.Zone
      zones = Grammar.choice [Grammar.exactly " hand" Zone.Hand, Grammar.exactly " graveyard" Zone.Graveyard]
      bound = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing)
      whose =
        Grammar.choice
          [ Grammar.exactly "your" Reference.you,
            bound (Reference.they "their"),
            bound (Reference.possessed Reference.thatPlayer),
            bound (Reference.possessed Reference.targetPlayer),
            Reference.possessed Reference.choosing,
            Reference.chosenTheir,
            -- What each player of several does is counted for that player.
            Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && Scope.whom s /= Just Reference.chosenPlayer) (Grammar.exactly "their" PlayerRef.Candidate)
          ]
   in Grammar.partial (\(p, z) -> Just (z, p)) (\(z, p) -> Just (p, z)) (Grammar.before " in " (Grammar.both whose zones))

counted :: Grammar Count -> Grammar Quantity.Quantity
counted = Grammar.embed Quantity.Count (\q -> case q of Quantity.Count c -> Just c; _ -> Nothing)

-- | What a number is said to be: "the number of creatures you control", "its
-- power" (CR 208.1).
amount :: Grammar Quantity.Quantity
amount =
  let many = objects Oracle.Filter.Plural
      twice = Grammar.embed (times 2) (\q -> case q of Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ (Quantity.Count c))) -> Just c; _ -> Nothing)
   in Grammar.choice [counted (Grammar.before "the number of " many), twice (Grammar.before "twice the number of " many), characteristic]

-- | A characteristic of an object named already.
characteristic :: Grammar Quantity.Quantity
characteristic =
  let measures =
        Grammar.spelled
          [ (Text.pack "power", Measure.Power),
            (Text.pack "toughness", Measure.Toughness),
            (Text.pack "mana value", Measure.ManaValue),
            (Text.pack "total toxic value", Measure.TotalKeywordValue KeywordFamily.Toxic)
          ]
      named = Grammar.exactly (Reference.self <> "'s") Target.selfSlot
      whose = Reference.lastKnown (Grammar.choice [named, Reference.pronoun "its", Reference.possessed Reference.that, Reference.possessed Reference.victim])
   in Grammar.partial
        (\(slot, m) -> Just (measured slot m))
        ( \q -> case q of
            Quantity.Measure m -> Just (Target.selfSlot, m)
            Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) -> Just (slot, m)
            _ -> Nothing
        )
        ( Grammar.choice
            [ Grammar.both (Grammar.after whose " ") measures,
              Grammar.both (Grammar.after (Reference.possessed (Reference.targetPermanent Oracle.Filter.Singular)) " ") measures,
              Grammar.partial (\(m, slot) -> Just (slot, m)) (\(slot, m) -> Just (m, slot)) (Grammar.both (Grammar.before "the " (Grammar.after measures " of ")) (Reference.targetPermanent Oracle.Filter.Singular))
            ]
        )

measured :: SlotName.SlotName -> Measure.Measure -> Quantity.Quantity
measured slot m = if slot == Target.selfSlot then Quantity.Measure m else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))

-- | A number read against the source while the instruction is about another
-- object, whose power a bare one would be.
sourced :: Quantity.Quantity -> Quantity.Quantity
sourced q = case q of
  Quantity.Measure _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  _ -> q

unsourced :: Quantity.Quantity -> Quantity.Quantity
unsourced q = case q of
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.Measure _)) | slot == Target.selfSlot -> inner
  _ -> q

-- | A change to power or toughness, which a power below zero does not turn
-- around (CR 107.1b).
floored :: Quantity.Quantity -> Quantity.Quantity
floored q = case sourced q of
  Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (floored n))
  n@(Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot _ (Quantity.Measure m))) | Foldable.elem m [Measure.Power, Measure.Toughness] -> Quantity.Arithmetic (Arithmetic.NonNegative n)
  n -> n

unfloored :: Quantity.Quantity -> Quantity.Quantity
unfloored q = case q of
  Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (unfloored n))
  Quantity.Arithmetic (Arithmetic.NonNegative n) -> unsourced n
  _ -> unsourced q

-- | So many for each object counted: "2 life for each creature you control".
perEach :: Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
perEach g =
  Grammar.partial
    ( \((n, a), c) -> case n of
        Quantity.Literal 1 -> Just (Quantity.Count c, a)
        Quantity.Literal k | k > 1 -> Just (times k c, a)
        _ -> Nothing
    )
    ( \(q, a) -> case q of
        Quantity.Count c -> Just ((Quantity.Literal 1, a), c)
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) (Quantity.Count c))) | k > 1 -> Just ((Quantity.Literal k, a), c)
        _ -> Nothing
    )
    (Grammar.both g (Grammar.before " for each " (objects Oracle.Filter.Singular)))

times :: Integer -> Count -> Quantity.Quantity
times k c = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) (Quantity.Count c)))

-- | 'perEach' for a number alone.
scaled :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
scaled g = Grammar.partial (Just . fst) (\q -> Just (q, ())) (perEach (Grammar.partial (\q -> Just (q, ())) (Just . fst) g))

-- | A sentence that may close by saying what its X is: "you gain X life,
-- where X is the number of creatures you control" (CR 107.3i). What is said
-- with that X comes to @share@ of it, which @unshare@ undoes, giving X too.
defining :: (Eq a) => (Quantity.Quantity -> a -> a) -> (a -> Maybe (Quantity.Quantity, a)) -> Grammar a -> Grammar a
defining share unshare g =
  let clause = Text.pack ", where x is "
      undefine s = s {Scope.defined = Nothing}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t ->
            Grammar.parse g s t
              <> ( do
                     Monad.guard (not (Text.null (snd (Text.Extra.breakOn clause t))))
                     (_, before, rest) <- Grammar.parse g s t
                     closing <- foldMap pure (Text.stripPrefix clause rest)
                     (q, closed, end) <- Grammar.parse amount before closing
                     (a, after, again) <- Grammar.parse g s {Scope.defined = Just q} t
                     Monad.guard (again == rest)
                     -- What X is may announce a target of its own: "cards in
                     -- target player's graveyard" (CR 115.1).
                     pure (share q a, (undefine after) {Scope.slots = Map.union (Scope.slots after) (Scope.slots closed), Scope.supply = Scope.supply closed, Scope.targeted = Scope.targeted closed}, end)
                 ),
          Grammar.render = \s a -> do
            let shared = unshare a
            (t, after) <- Grammar.render g s (maybe a snd shared)
            case Scope.defined after of
              Nothing -> Monad.guard (Maybe.isNothing shared) *> [(t, after)]
              Just q -> do
                Monad.guard (maybe (share q a == a) ((== q) . fst) shared)
                (n, end) <- Grammar.render amount after q
                [(t <> Text.pack ", where X is " <> n, undefine end)]
        }
