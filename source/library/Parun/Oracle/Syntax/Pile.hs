{-# LANGUAGE Safe #-}

-- Looking at the top cards of a library, and what is done with them: "put one of
-- them into your hand and the rest on the bottom of your library in any order"
-- (CR 701.20e, CR 401.4).
module Parun.Oracle.Syntax.Pile where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | The slots the cards looked at, the one card taken from among them, and
-- several so taken are held in, which no words name.
lookedSlot, takenSlot, revealedSlot :: SlotName.SlotName
lookedSlot = SlotName.MkSlotName (Text.pack "looked")
takenSlot = SlotName.MkSlotName (Text.pack "taken")
revealedSlot = SlotName.MkSlotName (Text.pack "revealed")

looking :: ObjectRef.ObjectRef -> Effect
looking ref = Effect.LookAt LookAt.MkLookAt {LookAt.ref = ref, LookAt.slot = lookedSlot, LookAt.looker = Reference.you}

looked :: Effect -> Maybe ObjectRef.ObjectRef
looked e = case e of
  Effect.LookAt x -> Just (LookAt.ref x)
  _ -> Nothing

-- | "Look at the top four cards of your library", "look at target player's hand".
look :: Grammar Effect
look =
  let top (n, who) = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = who, TopOfLibrary.count = n, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top}
      library = Grammar.choice [Grammar.exactly "your library" Reference.you, Grammar.after Reference.player "'s library"]
      hand slot = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.InSlot slot, EachCardInHiddenZone.filter = Nothing}
      several = Grammar.choice [Number.literal Number.several, Number.x]
      counted =
        Grammar.choice
          [ Grammar.exactly "the top card of " (Quantity.Literal 1),
            Grammar.before "the top " (Grammar.after several " cards of "),
            Grammar.after (Grammar.choice [Number.thatMuch "that many", Grammar.heard several]) " cards from the top of "
          ]
      seen ref s = case ref of
        ObjectRef.TopOfLibrary t ->
          let n = case TopOfLibrary.count t of
                Quantity.Literal k -> Just k
                _ -> Nothing
              piled = s {Scope.pile = Just Scope.MkPile {Scope.cards = lookedSlot, Scope.whose = TopOfLibrary.player t, Scope.left = n, Scope.parted = False}}
           in if n == Just 1 then holding Oracle.Filter.Singular lookedSlot piled else piled
        ObjectRef.EachCardInHiddenZone c
          | ZoneScope.InSlot slot <- EachCardInHiddenZone.scope c ->
              s {Scope.pile = Nothing, Scope.hand = Just Scope.MkHand {Scope.shownIn = lookedSlot, Scope.holder = PlayerRef.InSlot slot, Scope.entire = True, Scope.lookedAt = True}}
        _ -> s {Scope.pile = Nothing}
   in Grammar.embed looking looked . Grammar.before "look at " . Reference.noting seen . Count.defining (const id) (const Nothing) $
        Grammar.choice
          [ Grammar.embed top (\r -> case r of ObjectRef.TopOfLibrary t -> Just (TopOfLibrary.count t, TopOfLibrary.player t); _ -> Nothing) (Grammar.both counted library),
            Grammar.embed hand (\r -> case r of ObjectRef.EachCardInHiddenZone c | ZoneScope.InSlot slot <- EachCardInHiddenZone.scope c -> Just slot; _ -> Nothing) (Grammar.after (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer]) "'s hand")
          ]

-- | The scope in which "it", "that card" or "them" is what a slot holds.
holding :: Oracle.Filter.Number -> SlotName.SlotName -> Scope.Scope -> Scope.Scope
holding number slot s = s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = number == Oracle.Filter.Plural}

-- | Cards named already, in the zone they were named in.
held :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
held =
  let card = Grammar.admitting (\s _ -> Maybe.isJust (Scope.pile s) && Foldable.elem (Text.pack "card") (Scope.called s))
      said number = fmap (Grammar.embed ((,) number . ObjectRef.InSlot) (\r -> case r of (n, ObjectRef.InSlot slot) | n == number -> Just slot; _ -> Nothing) . card)
      others singular = fmap (Grammar.heard . singular)
   in Grammar.choice $
        said Oracle.Filter.Singular ([Reference.pronoun "it", Reference.pronoun "that card"] <> others Reference.pronoun ["the card", "the revealed card"])
          <> said Oracle.Filter.Plural (Reference.pronouns "them" : others Reference.pronouns ["those cards", "the revealed cards"])

-- | A pile as it stands and what is taken of it, each way.
from :: (Scope.Pile -> a -> Maybe b) -> (Scope.Pile -> b -> Maybe a) -> (b -> Scope.Pile -> Scope.Pile) -> Grammar a -> Grammar b
from make match after g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.opens g,
      Grammar.parse = \s t -> do
        pile <- foldMap pure (Scope.pile s)
        (a, s1, rest) <- Grammar.parse g s t
        b <- foldMap pure (make pile a)
        pure (b, s1 {Scope.pile = Just (after b pile)}, rest),
      Grammar.render = \s b -> do
        pile <- foldMap pure (Scope.pile s)
        a <- foldMap pure (match pile b)
        fmap (fmap (\s1 -> s1 {Scope.pile = Just (after b pile)})) (Grammar.render g s a)
    }

-- | Cards a player picks from among those looked at: "one of them", "up to two
-- creature cards from among them". No pronoun names anything after them.
chosen :: Grammar (HowMany.HowMany, ObjectRef.ObjectRef)
chosen =
  let make pile (n, f) = do
        -- The last card left is no choice.
        Monad.guard (not (Scope.parted pile && Scope.left pile == Just 1))
        Just
          ( n,
            ObjectRef.ChosenCardFromAmong
              ChosenCardFromAmong.MkChosenCardFromAmong
                { ChosenCardFromAmong.slot = Scope.cards pile,
                  ChosenCardFromAmong.filter = f,
                  ChosenCardFromAmong.count = n,
                  ChosenCardFromAmong.total = Nothing,
                  ChosenCardFromAmong.onePer = Nothing,
                  ChosenCardFromAmong.differentIn = Set.empty,
                  ChosenCardFromAmong.chooser = Reference.you,
                  ChosenCardFromAmong.pileChooser = Nothing,
                  ChosenCardFromAmong.faceUpPile = False,
                  ChosenCardFromAmong.selection = CardSelection.ByChoice,
                  ChosenCardFromAmong.rest = False
                }
          )
      match pile (n, r) = case r of
        ObjectRef.ChosenCardFromAmong c | make pile (n, ChosenCardFromAmong.filter c) == Just (n, r) -> Just (n, ChosenCardFromAmong.filter c)
        _ -> Nothing
      taking (n, _) pile =
        let less k = Monad.mfilter (>= 0) (fmap (subtract k) (Scope.left pile))
         in pile
              { Scope.parted = True,
                Scope.left = case n of
                  HowMany.Exactly (Quantity.Literal k) -> less k
                  _ -> Nothing
              }
      exact = Grammar.embed (HowMany.Exactly . Quantity.Literal) (\n -> case n of HowMany.Exactly (Quantity.Literal k) -> Just k; _ -> Nothing)
      ceiling_ = Grammar.embed (HowMany.UpTo . Just . Quantity.Literal) (\n -> case n of HowMany.UpTo (Just (Quantity.Literal k)) -> Just k; _ -> Nothing)
      lone = Grammar.exactly "up to one" (HowMany.UpTo (Just (Quantity.Literal 1)))
      many = Grammar.choice [exact Number.several, ceiling_ (Grammar.before "up to " Number.several), Grammar.exactly "any number of" (HowMany.UpTo Nothing)]
      anyCard :: Grammar HowMany.HowMany -> Grammar (HowMany.HowMany, Noun.Conjunct)
      anyCard = Grammar.partial (\n -> Just (n, Filter.And [])) (\(n, f) -> Monad.guard (f == Filter.And []) *> Just n)
      among g = Grammar.choice [Grammar.after g " from among them", Grammar.heard (Grammar.after g " from among those cards")]
      -- "Any number of them", "two of them", or "two" alone.
      ofThem = Grammar.choice [Grammar.word " of them", Grammar.heard (Grammar.word " of those cards"), Grammar.heard (Grammar.word "")]
      unsaid g = Grammar.partial (Just . fst) (\n -> Just (n, ())) (Grammar.both g ofThem)
      some = Grammar.choice [Grammar.exactly "any number of them" (HowMany.UpTo Nothing), Grammar.heard (Grammar.exactly "any number of those cards" (HowMany.UpTo Nothing))]
      phrase = Noun.filtered . Noun.phrase Noun.Card
      single = Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Cost.articled Noun.Card)
   in Reference.forgetting . from make match taking $
        Grammar.choice
          [ anyCard (Grammar.choice [unsaid (Grammar.choice [Grammar.exactly "one" HowMany.one, exact Number.several, lone, ceiling_ (Grammar.before "up to " Number.several)]), some]),
            Grammar.admitting (const ((/= Filter.And []) . snd)) . among $
              Grammar.choice
                [ single,
                  Grammar.both (Grammar.after lone " ") (phrase Oracle.Filter.Singular),
                  Grammar.both (Grammar.after many " ") (phrase Oracle.Filter.Plural)
                ]
          ]

-- | What is left of the cards looked at: "the rest", "the other".
rest_ :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
rest_ =
  let number pile = if Scope.left pile == Just 1 then Oracle.Filter.Singular else Oracle.Filter.Plural
      whole pile = (number pile, ObjectRef.InSlot (Scope.cards pile))
      remains pile = Scope.parted pile && Scope.left pile /= Just 0
      left literal agrees = from (\pile () -> Monad.guard (remains pile && agrees pile) *> Just (whole pile)) (\pile r -> Monad.guard (remains pile && agrees pile && r == whole pile)) (\_ pile -> pile {Scope.left = Just 0}) (Grammar.word literal)
      lone pile = Scope.left pile == Just 1
   in Reference.forgetting . Grammar.choice $
        [ left "the other" lone,
          left "the rest" (not . lone),
          Grammar.heard (left "the rest" lone),
          Grammar.heard (left "the rest of those cards" (const True)),
          Grammar.heard (left "one of them" lone),
          Grammar.heard (left "one" lone)
        ]

-- | Where cards are put: "into your hand", "on the bottom of your library in a
-- random order". Of one card no order is said.
destination :: Oracle.Filter.Number -> Grammar (Zone.Zone, (TapState.TapState, LibraryPlacement.LibraryPlacement))
destination number =
  let plainly zone = (zone, (TapState.Untapped, LibraryPlacement.defaultValue))
      library = (,) Zone.Library . (,) TapState.Untapped
      arranged end = library (LibraryPlacement.ArrangedBy ArrangedArrival.MkArrangedArrival {ArrangedArrival.position = end, ArrangedArrival.chooser = Reference.you})
      stated = library . LibraryPlacement.Stated
      mine s = fmap Scope.whose (Scope.pile s) == Just Reference.you
      own = Grammar.admitting (\s _ -> mine s)
      others = Grammar.admitting (\s _ -> Maybe.isJust (Scope.pile s) && not (mine s))
      single = number == Oracle.Filter.Singular
      -- Its owner arranges what goes to one end together (CR 401.4), who is you.
      mineTo =
        [ Grammar.exactly " into your hand" (plainly Zone.Hand),
          Grammar.exactly " into your graveyard" (plainly Zone.Graveyard)
        ]
          <> ( if single
                 then
                   [ Grammar.exactly " on top of your library" (stated LibraryPosition.Top),
                     Grammar.heard (Grammar.exactly " back on top of your library" (stated LibraryPosition.Top)),
                     Grammar.exactly " on the bottom of your library" (stated LibraryPosition.Bottom),
                     Grammar.heard (Grammar.exactly " on the bottom of your library in any order" (stated LibraryPosition.Bottom))
                   ]
                 else
                   [ Grammar.exactly " on the bottom of your library in any order" (stated LibraryPosition.Bottom),
                     Grammar.heard (Grammar.exactly " on the bottom in any order" (stated LibraryPosition.Bottom)),
                     Grammar.exactly " on top of your library in any order" (arranged LibraryPosition.Top),
                     Reference.laxly (Grammar.exactly " on the bottom of your library in any order" (arranged LibraryPosition.Bottom)),
                     Reference.laxly (Grammar.exactly " on the bottom in any order" (arranged LibraryPosition.Bottom))
                   ]
             )
          <> [ Grammar.exactly " on the bottom of your library in a random order" (library (LibraryPlacement.RandomOrder LibraryPosition.Bottom)),
               Grammar.heard (Grammar.exactly " on the bottom in a random order" (library (LibraryPlacement.RandomOrder LibraryPosition.Bottom)))
             ]
      theirsTo = do
        (whose, isHeard) <- [("their", id), ("that player's", Grammar.heard)]
        fmap isHeard $
          [ Grammar.exactly (" into " <> whose <> " graveyard") (plainly Zone.Graveyard),
            Grammar.exactly (" on the bottom of " <> whose <> " library in a random order") (library (LibraryPlacement.RandomOrder LibraryPosition.Bottom))
          ]
            <> ( if single
                   then
                     [ Grammar.exactly (" on top of " <> whose <> " library") (stated LibraryPosition.Top),
                       Grammar.exactly (" on the bottom of " <> whose <> " library") (stated LibraryPosition.Bottom)
                     ]
                   else
                     [ Grammar.exactly (" on top of " <> whose <> " library in any order") (arranged LibraryPosition.Top),
                       Grammar.exactly (" on the bottom of " <> whose <> " library in any order") (arranged LibraryPosition.Bottom)
                     ]
               )
      battlefield =
        [ Grammar.exactly " onto the battlefield tapped" (Zone.Battlefield, (TapState.Tapped, LibraryPlacement.defaultValue)),
          Grammar.exactly " onto the battlefield" (plainly Zone.Battlefield)
        ]
   in Grammar.choice (fmap own (mineTo <> battlefield) <> fmap others theirsTo)

-- | How an instruction to take cards is put.
data Manner
  = -- | "Put up to two creature cards from among them onto the battlefield".
    Told
  | -- | After "you may", which covers the instruction and not what comes after it.
    Offered
  | -- | "You may put up to two creature cards from among them onto the
    -- battlefield": the choice is of how many, and "the rest" is no choice.
    Allowed
  deriving (Bounded, Enum, Eq, Show)

-- | What is done with cards looked at, in one breath.
instruction :: Manner -> Grammar [Effect]
instruction manner =
  let only :: Grammar Effect -> Grammar [Effect]
      only = Grammar.embed pure (\as -> case as of [a] -> Just a; _ -> Nothing)
      moves = [reveal manner, exile manner]
   in case manner of
        Told -> Grammar.choice (only (arrange manner) : put manner : fmap only moves)
        Offered -> Grammar.choice (only (arrange manner) : put manner : fmap only moves)
        Allowed ->
          let -- "You may put one of them" as a choice of none or one.
              loosened = Reference.laxly (Grammar.partial (traverse loosen) (const Nothing) (instruction Offered))
           in Grammar.before "you may " (Grammar.choice [put manner, only (reveal manner), loosened])

-- | A card there is no need to take, chosen as up to one.
loosen :: Effect -> Maybe Effect
loosen e = case e of
  Effect.MoveToZone m
    | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m,
      ChosenCardFromAmong.count c == HowMany.one ->
        Just (Effect.MoveToZone m {MoveToZone.ref = ObjectRef.ChosenCardFromAmong c {ChosenCardFromAmong.count = HowMany.UpTo (Just (Quantity.Literal 1))}})
  _ -> Nothing

-- | 'chosen' as an instruction so put may name it.
picked :: Manner -> Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
picked manner =
  let bounded n = case n of
        HowMany.UpTo _ -> True
        HowMany.Exactly _ -> False
      admits n = case manner of
        Told -> True
        Offered -> not (bounded n)
        Allowed -> bounded n
      number n = if Foldable.elem n [HowMany.one, HowMany.UpTo (Just (Quantity.Literal 1))] then Oracle.Filter.Singular else Oracle.Filter.Plural
      match (k, r) = case r of
        ObjectRef.ChosenCardFromAmong c | number (ChosenCardFromAmong.count c) == k -> Just (ChosenCardFromAmong.count c, r)
        _ -> Nothing
   in Grammar.partial (\(n, r) -> Just (number n, r)) match (Grammar.admitting (const (admits . fst)) chosen)

-- | "Put one of them into your hand and the rest into your graveyard".
put :: Manner -> Grammar [Effect]
put manner =
  let told e = case e of
        Effect.MoveToZone m -> fmap (\number -> (number, MoveToZone.ref m)) [Oracle.Filter.Singular, Oracle.Filter.Plural]
        _ -> []
      place (number, ref) =
        Grammar.embed
          (putting ref)
          (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.zone m, (EntryRiders.tapped (MoveToZone.riders m), MoveToZone.placement m)); _ -> Nothing)
          (destination number)
      -- What is left on top is there already, and is arranged where it is.
      topmost = LibraryPlacement.ArrangedBy ArrangedArrival.MkArrangedArrival {ArrangedArrival.position = LibraryPosition.Top, ArrangedArrival.chooser = Reference.you}
      left ref = putting ref (Zone.Library, (TapState.Untapped, topmost))
      settle e = case e of
        Effect.MoveToZone m | MoveToZone.ref m == ObjectRef.InSlot lookedSlot, e == left (MoveToZone.ref m) -> arranging (MoveToZone.ref m)
        _ -> e
      unsettle e = case e of
        Effect.Arrange a | e == arranging (Arrange.ref a) -> Just (left (Arrange.ref a))
        _ -> Monad.guard (settle e == e) *> Just e
      placed subjects = Grammar.embed settle unsettle (Grammar.depending (Grammar.choice subjects) told place)
      first = placed (picked manner : (if manner == Allowed then [] else [held]) <> (Monad.guard (manner == Told) *> [rest_]))
      more = Grammar.before " and " (placed [picked Told, rest_])
      one = Grammar.partial (Just . pure) (\es -> case es of [e] -> Just e; _ -> Nothing) first
      two = Grammar.partial (\(a, b) -> Just [a, b]) (\es -> case es of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both first more)
      three =
        Grammar.partial
          (\(a, (b, c)) -> Just [a, b, c])
          (\es -> case es of [a, b, c] -> Just (a, (b, c)); _ -> Nothing)
          (Grammar.both first (Grammar.both (Grammar.before ", " (placed [picked Told])) (Grammar.before ", and " (placed [rest_]))))
   in Grammar.before "put " (Grammar.choice (one : (if manner == Offered then [] else [two, three])))

-- | "Reveal a creature card from among them", after which "it" is that card.
reveal :: Manner -> Grammar Effect
reveal manner =
  let revealing :: Maybe SlotName.SlotName -> ObjectRef.ObjectRef -> Effect
      revealing slot ref = Effect.Reveal Reveal.MkReveal {Reveal.ref = ref, Reveal.slot = slot, Reveal.revealer = Nothing}
      slotOf number = if number == Oracle.Filter.Singular then takenSlot else revealedSlot
      shown e = case e of
        Effect.Reveal r -> Just r
        _ -> Nothing
      taken, itself :: Grammar Effect
      taken =
        Reference.noting (\e s -> maybe s (\slot -> holding (if slot == takenSlot then Oracle.Filter.Singular else Oracle.Filter.Plural) slot s) (shown e >>= Reveal.slot)) $
          Grammar.embed
            (\(number, ref) -> revealing (Just (slotOf number)) ref)
            (shown Monad.>=> \r -> fmap (\slot -> (if slot == takenSlot then Oracle.Filter.Singular else Oracle.Filter.Plural, Reveal.ref r)) (Reveal.slot r))
            (picked manner)
      itself = Grammar.embed (revealing Nothing . snd) (fmap ((,) Oracle.Filter.Singular . Reveal.ref) . shown) held
   in Grammar.before "reveal " (Grammar.choice (taken : (Monad.guard (manner == Offered) *> [itself])))

-- | "Exile one of them".
exile :: Manner -> Grammar Effect
exile manner =
  let exiling (number, ref) = (number, putting ref (Zone.Exile, (TapState.Untapped, LibraryPlacement.defaultValue)))
      moved (number, e) = case e of
        Effect.MoveToZone m -> Just (number, MoveToZone.ref m)
        _ -> Nothing
      numbered = Grammar.embed exiling moved (Grammar.choice (picked manner : held : (Monad.guard (manner == Told) *> [rest_])))
      forms = fmap (\number -> Grammar.partial (\(n, e) -> Monad.guard (n == number) *> Just e) (Just . (,) number) numbered) [Oracle.Filter.Singular, Oracle.Filter.Plural]
   in Grammar.before "exile " (Grammar.choice forms)

arranging :: ObjectRef.ObjectRef -> Effect
arranging ref = Effect.Arrange Arrange.MkArrange {Arrange.ref = ref, Arrange.chooser = Reference.you, Arrange.end = Nothing, Arrange.slot = Nothing, Arrange.selection = CardSelection.ByChoice, Arrange.shuffleFirst = Nothing}

-- | "Put them back in any order", "put the rest back on top of your library in
-- any order" (CR 401.4).
arrange :: Manner -> Grammar Effect
arrange manner =
  let whole pile = Monad.guard (Scope.left pile /= Just 0) *> Just (ObjectRef.InSlot (Scope.cards pile))
      back parted literal agrees =
        let admits pile = Monad.guard (Scope.parted pile == parted && agrees (Scope.whose pile == Reference.you)) *> whole pile
         in from (\pile () -> admits pile) (\pile r -> Monad.guard (Just r == admits pile)) (\_ pile -> pile {Scope.left = Just 0}) (Grammar.word literal)
      every parted subject =
        [ back parted (subject <> " back in any order") (const True),
          Grammar.heard (back parted (subject <> " back on top of your library in any order") id),
          Grammar.heard (back parted (subject <> " back on top of that player's library in any order") not)
        ]
   in Grammar.embed arranging (\e -> case e of Effect.Arrange a -> Just (Arrange.ref a); _ -> Nothing) . Reference.forgetting . Grammar.before "put " $
        Grammar.choice (every False "them" <> (if manner == Told then every True "the rest" else []))

-- | What is asked of the one card looked at: "it's a land card", "it shares a
-- creature type with ~", "you don't put the card into your hand".
condition :: Grammar Condition.Condition
condition =
  let alone pile = Monad.guard (Scope.left pile == Just 1 && not (Scope.parted pile))
      bound pile = Filter.IsBound (Scope.cards pile)
      counting pile fs = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.members Zone.Library (Scope.whose pile) (Filter.And (bound pile : fs)))) Comparison.AtLeast (Quantity.Literal 1))
      asked pile c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (_ : fs) <- Count.Type.filter n, counting pile fs == c -> Just fs
        _ -> Nothing
      of_ = from (\pile fs -> alone pile *> Just (counting pile fs)) (\pile c -> alone pile *> asked pile c) (const id)
      described = Grammar.partial (Just . Noun.conjuncts) (\fs -> Monad.guard (not (Foldable.null fs)) *> Just (Noun.conjunction fs)) (Cost.articled Noun.Card)
      kin = [Filter.Shares Trait.CreatureType (Anchor.Bound Nothing Target.selfSlot)]
      unmoved :: [Grammar [Noun.Conjunct]]
      unmoved = do
        place <- ["into your hand", "onto the battlefield"]
        (name, isHeard) <- [("the card ", id), ("it ", Grammar.heard), ("that card ", Grammar.heard)]
        [isHeard (Grammar.exactly ("you don't put " <> name <> place) [])]
   in of_ . Grammar.choice $
        [ Grammar.before "it's " described,
          Grammar.exactly ("it shares a creature type with " <> Reference.self) kin
        ]
          <> unmoved

putting :: ObjectRef.ObjectRef -> (Zone.Zone, (TapState.TapState, LibraryPlacement.LibraryPlacement)) -> Effect
putting ref (zone, (tapped, placement)) =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref,
        MoveToZone.zone = zone,
        MoveToZone.riders = EntryRiders.defaultValue {EntryRiders.tapped = tapped},
        MoveToZone.slot = Nothing,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = placement,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }
