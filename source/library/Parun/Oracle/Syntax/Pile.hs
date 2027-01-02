{-# LANGUAGE Safe #-}

-- Looking at the top cards of a library, and what is done with them: "put one of
-- them into your hand and the rest on the bottom of your library in any order"
-- (CR 701.20e, CR 401.4).
module Parun.Oracle.Syntax.Pile where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Condition as Syntax.Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | The slots the cards looked at, the one card taken from among them, several
-- so taken, and the cards revealed or exiled from the top are held in, which no
-- words name.
lookedSlot, takenSlot, revealedSlot, shownSlot, exiledSlot, milledSlot, putSlot :: SlotName.SlotName
lookedSlot = SlotName.MkSlotName (Text.pack "looked")
shownSlot = SlotName.MkSlotName (Text.pack "shown")
exiledSlot = SlotName.MkSlotName (Text.pack "exiled")
milledSlot = SlotName.MkSlotName (Text.pack "milled")
putSlot = SlotName.MkSlotName (Text.pack "put")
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
  let hand slot = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.InSlot slot, EachCardInHiddenZone.filter = Nothing}
      -- "The creature cards in target opponent's hand".
      partly slot f = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.InSlot slot, EachCardInHiddenZone.filter = Just f}
      some = Grammar.both (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) (Grammar.before " in " (Grammar.after Reference.targetPlayer "'s hand"))
      seen ref s = case ref of
        ObjectRef.TopOfLibrary _ -> piling Scope.Looked ref s
        ObjectRef.EachCardInHiddenZone _ -> piling Scope.Looked ref s
        _ -> s {Scope.pile = Nothing}
   in Grammar.embed looking looked . Grammar.before "look at " . Reference.noting seen . Count.defining (const id) (const Nothing) $
        Grammar.choice
          [ topCards whoseLibrary,
            Grammar.embed hand (\r -> case r of ObjectRef.EachCardInHiddenZone c | ZoneScope.InSlot slot <- EachCardInHiddenZone.scope c -> Just slot; _ -> Nothing) (Grammar.after (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer]) "'s hand"),
            Grammar.embed
              (\(f, slot) -> partly slot f)
              (\r -> case r of ObjectRef.EachCardInHiddenZone c | ZoneScope.InSlot slot <- EachCardInHiddenZone.scope c -> fmap (flip (,) slot) (EachCardInHiddenZone.filter c); _ -> Nothing)
              (Grammar.choice [Grammar.before "the " some, Scope.rarely (Grammar.before "all " some)])
          ]

-- | Whose library an instruction to you names.
whoseLibrary :: Grammar PlayerRef.PlayerRef
whoseLibrary =
  Grammar.choice
    [ Grammar.exactly "your library" Reference.you,
      Grammar.after Reference.player "'s library",
      Scope.rarely (Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.they "their library"))
    ]

-- | "The top card of your library", "the top four cards of their library", the
-- last words given.
topCards :: Grammar PlayerRef.PlayerRef -> Grammar ObjectRef.ObjectRef
topCards whose =
  let top (n, who) = topOf who n
      several = Grammar.choice [Number.literal Number.several, Number.x]
      counted =
        Grammar.choice
          [ Grammar.exactly "the top card of " (Quantity.Literal 1),
            Grammar.before "the top " (Grammar.after several " cards of "),
            Grammar.before "the top " (Grammar.after (Number.stepped Number.unsaid) " cards of "),
            Grammar.after (Grammar.choice [Number.thatMuch "that many", Scope.rarely several]) " cards from the top of ",
            Grammar.before "cards equal to " (Grammar.after Count.amount " from the top of ")
          ]
      -- "The bottom creature card of your library", "the bottom card of target
      -- opponent's library".
      lowest =
        Grammar.embed
          (\(f, who) -> ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = who, TopOfLibrary.count = Quantity.Literal 1, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Bottom, TopOfLibrary.filter = f})
          (\r -> case r of ObjectRef.TopOfLibrary t | TopOfLibrary.count t == Quantity.Literal 1, TopOfLibrary.end t == LibraryPosition.Bottom -> Just (TopOfLibrary.filter t, TopOfLibrary.player t); _ -> Nothing)
          (Grammar.before "the bottom " (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) " of ") whose))
   in Grammar.choice
        [ Grammar.embed top (\r -> case r of ObjectRef.TopOfLibrary t -> Just (TopOfLibrary.count t, TopOfLibrary.player t); _ -> Nothing) (Grammar.both counted whose),
          Grammar.mentioning "the bottom " lowest
        ]

topOf :: PlayerRef.PlayerRef -> Quantity.Quantity -> ObjectRef.ObjectRef
topOf who n = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = who, TopOfLibrary.count = n, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top, TopOfLibrary.filter = Filter.And []}

-- | "Cards from the top of your library until you reveal a land card", the words
-- given saying who does what.
walked :: String -> Grammar PlayerRef.PlayerRef -> Grammar ObjectRef.ObjectRef
walked until_ whose =
  let make (who, (n, f)) =
        ObjectRef.TopOfLibraryUntil
          TopOfLibraryUntil.MkTopOfLibraryUntil
            { TopOfLibraryUntil.player = who,
              TopOfLibraryUntil.filter = f,
              TopOfLibraryUntil.weight = Quantity.Literal 1,
              TopOfLibraryUntil.count = n,
              TopOfLibraryUntil.cap = Nothing,
              TopOfLibraryUntil.deck = Nothing,
              TopOfLibraryUntil.end = LibraryPosition.Top
            }
      match r = case r of
        ObjectRef.TopOfLibraryUntil t -> Just (TopOfLibraryUntil.player t, (TopOfLibraryUntil.count t, TopOfLibraryUntil.filter t))
        _ -> Nothing
      one = Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) (Cost.articled Noun.Card)
      many = Grammar.both (Grammar.after (Grammar.choice [Number.thatMuch "that many", Number.literal Number.several, Number.x]) " ") (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))
   in Grammar.embed make match (Grammar.before "cards from the top of " (Grammar.both (Grammar.after whose until_) (Grammar.choice [one, many])))

-- | A pile nothing has been said of yet.
heap :: Scope.Act -> PlayerRef.PlayerRef -> Scope.Pile
heap act who = Scope.MkPile {Scope.cards = slotFor act, Scope.act = act, Scope.whose = who, Scope.left = Nothing, Scope.parted = False, Scope.sought = Nothing, Scope.several = False, Scope.taken = Nothing, Scope.contingent = False, Scope.veiled = False}

-- | Cards of one library or several, which the words after are about.
piling :: Scope.Act -> ObjectRef.ObjectRef -> Scope.Scope -> Scope.Scope
piling act ref s =
  let slot = slotFor act
      pile = heap act
      -- What is counted as "revealed this way".
      seen = if act == Scope.Revealed then s {Scope.shown = Just slot} else s
      forgotten = seen {Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}
      alone who = case who of
        PlayerRef.Relative relation -> relation == PlayerRelation.You
        _ -> True
   in case ref of
        ObjectRef.TopOfLibrary t ->
          let who = TopOfLibrary.player t
              n = case TopOfLibrary.count t of
                Quantity.Literal k | alone who -> Just k
                _ -> Nothing
              piled = seen {Scope.pile = Just (pile who) {Scope.left = n}}
           in case n of
                Just 1 -> holding Oracle.Filter.Singular slot piled
                _ | act == Scope.Looked -> piled
                _ -> holding Oracle.Filter.Plural slot piled
        ObjectRef.TopOfLibraryUntil t ->
          forgotten {Scope.pile = Just (pile (TopOfLibraryUntil.player t)) {Scope.sought = Just (TopOfLibraryUntil.filter t), Scope.several = TopOfLibraryUntil.count t /= Quantity.Literal 1}}
        ObjectRef.EachCardInHiddenZone c
          | ZoneScope.InSlot holder <- EachCardInHiddenZone.scope c ->
              s {Scope.pile = Nothing, Scope.hand = Just Scope.MkHand {Scope.shownIn = lookedSlot, Scope.holder = PlayerRef.InSlot holder, Scope.entire = Maybe.isNothing (EachCardInHiddenZone.filter c), Scope.lookedAt = True}}
        _ -> s

slotFor :: Scope.Act -> SlotName.SlotName
slotFor act = case act of
  Scope.Looked -> lookedSlot
  Scope.Revealed -> shownSlot
  Scope.Exiled -> exiledSlot
  Scope.Milled -> milledSlot

-- | "Reveal the top card of your library", "exile cards from the top of your
-- library until you exile a nonland card" (CR 701.20a, CR 701.13a).
turned :: Grammar Effect
turned =
  Grammar.choice
    [ turning Scope.Revealed (Grammar.before "reveal " (Grammar.choice [topCards whoseLibrary, walked " until you reveal " whoseLibrary])),
      turning Scope.Exiled (Grammar.before "exile " (Grammar.choice [topCards whoseLibrary, walked " until you exile " whoseLibrary]))
    ]

-- | "Reveals the top card of their library", said of a player, or "exile that
-- many cards from the top of their library" of one who may.
turns :: Mood.Person -> PlayerRef.PlayerRef -> Grammar Effect
turns person who =
  let their = Grammar.exactly "their library" who
      verb_ base = if person == Mood.Third then base <> "s " else base <> " "
      until_ verb = Grammar.choice [walked (" until they " <> verb <> " ") their, Scope.rarely (walked (" until that player " <> verb <> "s ") their)]
   in Grammar.choice
        [ turning Scope.Revealed (Grammar.before (verb_ "reveal") (Grammar.choice [topCards their, until_ "reveal"])),
          turning Scope.Exiled (Grammar.before (verb_ "exile") (Grammar.choice [topCards their, until_ "exile"]))
        ]

turning :: Scope.Act -> Grammar ObjectRef.ObjectRef -> Grammar Effect
turning act g =
  let slot = slotFor act
      make (ref, down) = case act of
        Scope.Exiled -> case putting ref (Zone.Exile, (TapState.Untapped, LibraryPlacement.defaultValue)) of
          Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = Just slot, MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.exiledFaceDown = down}}
          e -> e
        _ -> Effect.Reveal Reveal.MkReveal {Reveal.ref = ref, Reveal.slot = Just slot, Reveal.revealer = Nothing}
      match e = case e of
        Effect.Reveal r -> Just (Reveal.ref r, False)
        Effect.MoveToZone m -> Just (MoveToZone.ref m, EntryRiders.exiledFaceDown (MoveToZone.riders m))
        _ -> Nothing
      up = Grammar.exactly "" False
      veiling (_, down) s = s {Scope.pile = fmap (\p -> p {Scope.veiled = down}) (Scope.pile s)}
   in Grammar.embed make match . Reference.noting veiling $ Grammar.both (Reference.noting (piling act) g) (if act == Scope.Exiled then Grammar.choice [facing, up] else up)

-- | Whether what is exiled is exiled face down (CR 406.3).
facing :: Grammar Bool
facing = Grammar.exactly " face down" True

-- | Leave to play cards in exile.
permission :: Duration.Duration -> PermissionVerb.PermissionVerb -> ObjectRef.ObjectRef -> ManaSpending.ManaSpending -> Effect
permission duration verb ref spending =
  Effect.GrantPlayFromExile
    GrantPlayFromExile.MkGrantPlayFromExile
      { GrantPlayFromExile.duration = duration,
        GrantPlayFromExile.player = Reference.you,
        GrantPlayFromExile.ref = ref,
        GrantPlayFromExile.spending = spending,
        GrantPlayFromExile.alternativeCost = Nothing,
        GrantPlayFromExile.condition = Nothing,
        GrantPlayFromExile.verb = verb,
        GrantPlayFromExile.increase = 0,
        GrantPlayFromExile.increaseUnless = Nothing,
        GrantPlayFromExile.landEnters = TapState.Untapped,
        GrantPlayFromExile.spellEnters = TapState.Untapped,
        GrantPlayFromExile.upTo = Nothing,
        GrantPlayFromExile.keywords = [],
        GrantPlayFromExile.zone = GrantZone.Exile,
        GrantPlayFromExile.matching = Filter.And [],
        GrantPlayFromExile.origin = PlayPermissionOrigin.Granted
      }

-- | The scope in which "it", "that card" or "them" is what a slot holds.
holding :: Oracle.Filter.Number -> SlotName.SlotName -> Scope.Scope -> Scope.Scope
holding number slot s = s {Scope.antecedent = [slot], Scope.called = [Text.pack "card"], Scope.gathered = Nothing, Scope.plural = number == Oracle.Filter.Plural}

-- | Cards named already, in the zone they were named in.
held :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
held =
  let -- Not the source, where it has been named since.
      card = Grammar.admitting (\s slot -> slot /= Target.selfSlot && Maybe.isJust (Scope.pile s) && Foldable.elem (Text.pack "card") (Scope.called s))
      -- The one card of a pile, whatever else has been named since.
      lone = Grammar.admitting (\s _ -> Foldable.notElem (Text.pack "card") (Scope.called s) || Foldable.elem Target.selfSlot (Scope.antecedent s)) . only
      only literal =
        let one pile = Monad.guard (Scope.left pile == Just 1 && not (Scope.parted pile)) *> Just (Oracle.Filter.Singular, ObjectRef.InSlot (Scope.cards pile))
         in from (\pile () -> one pile) (\pile r -> Monad.guard (Just r == one pile)) (const id) (Grammar.word literal)
      said number = fmap (Grammar.embed ((,) number . ObjectRef.InSlot) (\r -> case r of (n, ObjectRef.InSlot slot) | n == number -> Just slot; _ -> Nothing) . card)
      others singular = fmap (Scope.rarely . singular)
   in Grammar.choice $
        said Oracle.Filter.Singular ([Reference.pronoun "it", Reference.pronoun "that card"] <> others Reference.pronoun ["the card", "the revealed card"])
          <> said Oracle.Filter.Plural ([Reference.pronouns "those cards", Reference.pronouns "them"] <> others Reference.pronouns ["the revealed cards"])
          <> [lone "that card", Scope.rarely (lone "the revealed card"), Scope.rarely (Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Exiled) (only "the exiled card")), found]

-- | "That card", the one the cards went on until, or "those cards", several.
found :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
found =
  let among pile = fmap (\f -> ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) f False)) (Scope.sought pile)
      said number literal =
        let admits pile = Monad.guard (not (Scope.parted pile) && Scope.several pile == (number == Oracle.Filter.Plural)) *> fmap ((,) number) (among pile)
         in from (\pile () -> admits pile) (\pile r -> Monad.guard (Just r == admits pile)) (\_ pile -> pile {Scope.parted = True}) (Grammar.word literal)
      described =
        from
          (\pile f -> Monad.guard (not (Scope.parted pile) && Scope.several pile && Scope.sought pile == Just f) *> fmap ((,) Oracle.Filter.Plural) (among pile))
          (\pile r -> Monad.guard (not (Scope.parted pile) && Scope.several pile && Just r == fmap ((,) Oracle.Filter.Plural) (among pile)) *> Scope.sought pile)
          (\_ pile -> pile {Scope.parted = True})
          (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))
   in Reference.forgetting . Grammar.choice $
        [ said Oracle.Filter.Singular "that card",
          Scope.rarely (said Oracle.Filter.Singular "it"),
          Scope.rarely (said Oracle.Filter.Singular "the card"),
          Grammar.before "those " described
        ]

-- | "All land cards revealed this way", "all Goblin cards from among them".
eachOf :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
eachOf =
  let ref pile f = (Oracle.Filter.Plural, ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) f False))
      described = numbered Oracle.Filter.Plural
      numbered number admits =
        from
          (\pile f -> Monad.guard (admits pile && not (Scope.parted pile) && f /= Filter.And []) *> Just (ref pile f))
          (\pile r -> case r of (_, ObjectRef.EachCardFromAmong e) | admits pile, not (Scope.parted pile), r == ref pile (EachCardFromAmong.filter e) -> Just (EachCardFromAmong.filter e); _ -> Nothing)
          (\(_, r) pile -> pile {Scope.parted = True, Scope.left = Nothing, Scope.sought = case r of ObjectRef.EachCardFromAmong e -> Just (EachCardFromAmong.filter e); _ -> Nothing})
          (Noun.filtered (Noun.phrase Noun.Card number))
      way act = described ((== act) . Scope.act)
      worded =
        [ Grammar.after (way Scope.Revealed) " revealed this way",
          Grammar.after (way Scope.Exiled) " exiled this way",
          Grammar.after (way Scope.Milled) " milled this way",
          Grammar.after (described (const True)) " from among them",
          Scope.rarely (Grammar.after (described (const True)) " from among those cards"),
          Scope.rarely (Grammar.after (way Scope.Revealed) " from among the revealed cards")
        ]
   in Reference.forgetting (Grammar.choice (fmap (Grammar.before "all ") worded <> fmap (Scope.rarely . Grammar.before "the ") worded <> [Scope.rarely (Grammar.before "each " (Grammar.after (numbered Oracle.Filter.Singular (const True)) " from among them"))]))

-- | All the cards revealed or exiled, whatever has become of some.
entire :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
entire =
  let ref pile = (Oracle.Filter.Plural, ObjectRef.InSlot (Scope.cards pile))
      all_ act literal =
        let admits pile = Monad.guard (Scope.act pile == act && Scope.left pile /= Just 0) *> Just (ref pile)
         in from (\pile () -> admits pile) (\pile r -> Monad.guard (Just r == admits pile)) (\_ pile -> pile {Scope.parted = True, Scope.left = Just 0}) (Grammar.word literal)
      -- "Reveal cards until you reveal two creature cards. Put those cards ...":
      -- the ones sought, if there is a rest.
      ones pile = Monad.guard (Scope.act pile == Scope.Revealed && Scope.several pile && not (Scope.parted pile)) *> fmap (\f -> (Oracle.Filter.Plural, ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) f False))) (Scope.sought pile)
      lumped = Grammar.admitting (\s _ -> not (Foldable.any Scope.several (Scope.pile s))) (all_ Scope.Revealed "those cards")
      sought_ = from (\pile () -> ones pile) (\pile r -> Monad.guard (Just r == ones pile)) (\_ pile -> pile {Scope.parted = True, Scope.left = Nothing}) (Grammar.word "those cards")
   in Reference.forgetting . Grammar.choice $
        [ all_ Scope.Revealed "the revealed cards",
          Scope.rarely (all_ Scope.Revealed "all cards revealed this way"),
          Scope.rarely (all_ Scope.Revealed "the cards revealed this way"),
          Scope.rarely (Grammar.foreseeing ["the rest"] (Grammar.choice [sought_, lumped]) (all_ Scope.Revealed "those cards")),
          all_ Scope.Exiled "the exiled cards",
          Scope.rarely (all_ Scope.Exiled "those exiled cards"),
          Scope.rarely (all_ Scope.Exiled "all cards exiled this way"),
          Scope.rarely (all_ Scope.Exiled "cards exiled this way")
        ]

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

-- | So many cards you choose from among those a slot holds.
amongst :: SlotName.SlotName -> HowMany.HowMany -> Noun.Conjunct -> ChosenCardFromAmong.ChosenCardFromAmong
amongst slot n f =
  ChosenCardFromAmong.MkChosenCardFromAmong
    { ChosenCardFromAmong.slot = slot,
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

-- | Cards a player picks from among those looked at: "one of them", "up to two
-- creature cards from among them". No pronoun names anything after them.
chosen :: Grammar (HowMany.HowMany, ObjectRef.ObjectRef)
chosen =
  let make pile (n, f) = do
        -- The last card left is no choice.
        Monad.guard (not (Scope.parted pile && Scope.left pile == Just 1))
        Just (n, ObjectRef.ChosenCardFromAmong (amongst (Scope.cards pile) n f))
      match pile (n, r) = case r of
        ObjectRef.ChosenCardFromAmong c | make pile (n, ChosenCardFromAmong.filter c) == Just (n, r) -> Just (n, ChosenCardFromAmong.filter c)
        _ -> Nothing
      taking (n, _) pile =
        let less k = Monad.mfilter (>= 0) (fmap (subtract k) (Scope.left pile))
         in pile
              { Scope.parted = True,
                -- The rest may be of the kind sought.
                Scope.sought = Nothing,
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
      among g = Grammar.choice (Grammar.after g " from among them" : Scope.rarely (Grammar.after g " from among those cards") : fmap (Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Milled) . Grammar.after g) [" from among the cards milled this way", " from among the milled cards", " milled this way"])
      -- "Any number of them", "two of them", or "two" alone.
      ofThem = Grammar.choice [Grammar.word " of them", Scope.rarely (Grammar.word " of those cards"), Scope.rarely (Grammar.word "")]
      unsaid g = Grammar.partial (Just . fst) (\n -> Just (n, ())) (Grammar.both g ofThem)
      some = Grammar.choice [Grammar.exactly "any number of them" (HowMany.UpTo Nothing), Scope.rarely (Grammar.exactly "any number of those cards" (HowMany.UpTo Nothing))]
      phrase = Noun.workedOut . Noun.filtered . Noun.phrase Noun.Card
      single = Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Noun.workedOut (Cost.articled Noun.Card))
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
      all_ pile = (number pile, ObjectRef.InSlot (Scope.cards pile))
      -- What was put elsewhere by its description is none of the rest, though it
      -- may not have been able to go there; what was picked is a new object if it
      -- did (CR 400.7).
      remaining pile = Just (Maybe.fromMaybe (all_ pile) (others pile))
      others pile = fmap (\f -> (number pile, ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong (Scope.cards pile) (Filter.Not f) False))) (Scope.sought pile)
      remains pile = Scope.parted pile && Scope.left pile /= Just 0
      left literal agrees =
        let being what = from (\pile () -> Monad.guard (remains pile && agrees pile) *> what pile) (\pile r -> Monad.guard (remains pile && agrees pile && Just r == what pile)) (\_ pile -> pile {Scope.left = Just 0}) (Grammar.word literal)
         in Grammar.choice [being remaining, Reference.laxly (being (Just . all_))]
      revealed literal = Scope.rarely (left literal ((== Scope.Revealed) . Scope.act))
      -- A card cast is a new object (CR 400.7), so none of them is it, and the one
      -- the cards went on until is among them if it was not.
      uncast act literal =
        let whole pile = Monad.guard (Scope.parted pile && Scope.act pile == act && Scope.left pile /= Just 0) *> Just (all_ pile)
         in Scope.rarely (from (\pile () -> whole pile) (\pile r -> Monad.guard (Just r == whole pile)) (\_ pile -> pile {Scope.left = Just 0}) (Grammar.word literal))
      lone pile = Scope.left pile == Just 1
   in Reference.forgetting . Grammar.choice $
        [ left "the other" lone,
          left "the rest" (not . lone),
          Scope.rarely (left "the rest" lone),
          Scope.rarely (left "the rest of those cards" (const True)),
          revealed "all other cards revealed this way",
          revealed "the rest of the revealed cards",
          revealed "the rest of the cards revealed this way",
          revealed "the other cards revealed this way",
          uncast Scope.Exiled "the exiled cards not cast this way",
          uncast Scope.Exiled "the exiled cards that weren't cast this way",
          uncast Scope.Exiled "all cards exiled this way that weren't cast",
          uncast Scope.Revealed "all revealed cards not cast this way",
          Scope.rarely (left "one of them" lone),
          Scope.rarely (left "one" lone)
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
                     Scope.rarely (Grammar.exactly " back on top of your library" (stated LibraryPosition.Top)),
                     Grammar.exactly " on the bottom of your library" (stated LibraryPosition.Bottom),
                     Scope.rarely (Grammar.exactly " on the bottom of your library in any order" (stated LibraryPosition.Bottom))
                   ]
                 else
                   [ Grammar.exactly " on the bottom of your library in any order" (stated LibraryPosition.Bottom),
                     Scope.rarely (Grammar.exactly " on the bottom in any order" (stated LibraryPosition.Bottom)),
                     Grammar.exactly " on top of your library in any order" (arranged LibraryPosition.Top),
                     Reference.laxly (Grammar.exactly " on the bottom of your library in any order" (arranged LibraryPosition.Bottom)),
                     Reference.laxly (Grammar.exactly " on the bottom in any order" (arranged LibraryPosition.Bottom))
                   ]
             )
          <> [ Grammar.exactly " on the bottom of your library in a random order" (library (LibraryPlacement.RandomOrder LibraryPosition.Bottom)),
               Scope.rarely (Grammar.exactly " on the bottom in a random order" (library (LibraryPlacement.RandomOrder LibraryPosition.Bottom)))
             ]
      theirsTo = do
        (whose, isHeard) <- [("their", id), ("that player's", Scope.rarely), ("that", Scope.rarely)]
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
      -- Whoever is told to puts it there, and controls it (CR 110.2a).
      taken = Grammar.exactly " onto the battlefield under your control" (plainly Zone.Battlefield)
   in Grammar.choice (fmap own (mineTo <> battlefield) <> fmap others (taken : theirsTo))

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
        Told -> Grammar.choice (only (arrange manner) : put manner : separated : only singled : facedown manner : fmap only moves)
        Offered -> Grammar.choice (only (arrange manner) : put manner : facedown manner : fmap only moves)
        Allowed ->
          let -- "You may put one of them" as a choice of none or one.
              loosened = Reference.laxly (Grammar.partial (traverse loosen) (const Nothing) (instruction Offered))
           in Grammar.before "you may " (Grammar.choice [put manner, only (reveal manner), loosened])

-- | "Exile one of them face down", "exile it face down", which having looked at it
-- you may go on doing (CR 406.3).
facedown :: Manner -> Grammar [Effect]
facedown manner =
  let hiding number = Reference.noting (const (concealing number)) (Grammar.partial (Just . hide) hid (Grammar.before "exile " (Grammar.after (ofNumber number (Grammar.choice [picked manner, held, everyOne])) " face down")))
      -- All the cards looked at, which are several.
      everyOne =
        let whole pile = Monad.guard (not (Scope.parted pile) && Scope.left pile /= Just 1) *> Just (Oracle.Filter.Plural, ObjectRef.InSlot (Scope.cards pile))
         in from (\pile () -> whole pile) (\pile r -> Monad.guard (Just r == whole pile)) (\_ pile -> pile {Scope.parted = True, Scope.left = Just 0}) (Grammar.choice [Grammar.word "those cards", Scope.rarely (Grammar.word "them")])
   in Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Looked) (Grammar.choice (fmap hiding [Oracle.Filter.Singular, Oracle.Filter.Plural]))

-- | Cards exiled face down, which you may look at.
hide :: ObjectRef.ObjectRef -> [Effect]
hide ref = case putting ref (Zone.Exile, (TapState.Untapped, LibraryPlacement.defaultValue)) of
  Effect.MoveToZone m -> [Effect.MoveToZone m {MoveToZone.slot = Just exiledSlot, MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.exiledFaceDown = True}}, Effect.GrantLookAtExiled GrantLookAtExiled.MkGrantLookAtExiled {GrantLookAtExiled.cards = ObjectRef.InSlot exiledSlot, GrantLookAtExiled.player = Reference.you, GrantLookAtExiled.followsExiler = False}]
  e -> [e]

-- | 'hide', undone.
hid :: [Effect] -> Maybe ObjectRef.ObjectRef
hid es = case es of
  Effect.MoveToZone m : _ | hide (MoveToZone.ref m) == es -> Just (MoveToZone.ref m)
  _ -> Nothing

-- | The scope once 'hide' has exiled so many.
concealing :: Oracle.Filter.Number -> Scope.Scope -> Scope.Scope
concealing number s = s {Scope.hidden = Just (exiledSlot, number == Oracle.Filter.Plural)}

-- | "An opponent separates those cards into two piles. Put one pile into your
-- hand and the other into your graveyard", or you do and an opponent chooses.
separated :: Grammar [Effect]
separated =
  let opponent = PlayerRef.Relative PlayerRelation.Opponent
      -- Cards only you have seen are parted face down and face up (CR 700.3).
      parts pile (separator, chooser) = do
        Monad.guard (Scope.whose pile == Reference.you && not (Scope.parted pile))
        faced <- case Scope.act pile of
          Scope.Revealed -> Just False
          Scope.Looked | separator == Reference.you -> Just True
          _ -> Nothing
        let one = ObjectRef.ChosenCardFromAmong (amongst (Scope.cards pile) (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.chooser = separator, ChosenCardFromAmong.pileChooser = Just chooser, ChosenCardFromAmong.faceUpPile = faced}
            into zone ref = putting ref (zone, (TapState.Untapped, LibraryPlacement.defaultValue))
        Just [into Zone.Hand one, into Zone.Graveyard (ObjectRef.InSlot (Scope.cards pile))]
      ways = [(opponent, Reference.you), (Reference.you, opponent)]
      unseen = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Looked)
      shown = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Revealed)
      ending = ". put that pile into your hand and the other into your graveyard"
   in Reference.forgetting . from parts (\pile es -> Foldable.find (\way -> parts pile way == Just es) ways) (\_ pile -> pile {Scope.parted = True, Scope.left = Just 0}) $
        Grammar.choice
          [ Grammar.exactly "an opponent separates those cards into two piles. put one pile into your hand and the other into your graveyard" (opponent, Reference.you),
            shown (Grammar.exactly ("separate them into two piles. an opponent chooses one of those piles" <> ending) (Reference.you, opponent)),
            unseen (Grammar.exactly ("separate them into a face-down pile and a face-up pile. an opponent chooses one of those piles" <> ending) (Reference.you, opponent)),
            Scope.rarely (unseen (Grammar.exactly ("separate them into a face-down pile and a face-up pile. an opponent chooses one of the piles" <> ending) (Reference.you, opponent)))
          ]

-- | "Target opponent looks at the top three cards of your library and separates
-- them into a face-down pile and a face-up pile. Put one pile into your hand and
-- the other into your graveyard" (CR 700.3).
scrutinized :: Grammar [Effect]
scrutinized =
  let make (slot, ref) =
        [ Effect.LookAt LookAt.MkLookAt {LookAt.ref = ref, LookAt.slot = lookedSlot, LookAt.looker = PlayerRef.InSlot slot},
          into Zone.Hand (ObjectRef.ChosenCardFromAmong (amongst lookedSlot (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.chooser = PlayerRef.InSlot slot, ChosenCardFromAmong.pileChooser = Just Reference.you, ChosenCardFromAmong.faceUpPile = True}),
          into Zone.Graveyard (ObjectRef.InSlot lookedSlot)
        ]
      into zone ref = putting ref (zone, (TapState.Untapped, LibraryPlacement.defaultValue))
      match es = case es of
        Effect.LookAt l : _ | PlayerRef.InSlot slot <- LookAt.looker l -> Monad.mfilter ((== es) . make) (Just (slot, LookAt.ref l))
        _ -> Nothing
      library = Grammar.exactly "your library" Reference.you
   in Grammar.mentioning " and separates them into a face-down pile and a face-up pile" . Reference.forgetting . Grammar.partial (Just . make) match $
        Grammar.both (Grammar.after Reference.targetPlayer " looks at ") (Grammar.after (topCards library) " and separates them into a face-down pile and a face-up pile. put one pile into your hand and the other into your graveyard")

-- | "Exile up to five target cards from your graveyard and separate them into two
-- piles. An opponent chooses one of those piles. Put that pile into your hand and
-- the other into your graveyard", of what was exiled last.
regrouped :: Grammar [Effect]
regrouped =
  let make slot =
        [ into Zone.Hand (ObjectRef.ChosenCardFromAmong (amongst slot (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.pileChooser = Just (PlayerRef.Relative PlayerRelation.Opponent)}),
          into Zone.Graveyard (ObjectRef.InSlot slot)
        ]
      into zone ref = putting ref (zone, (TapState.Untapped, LibraryPlacement.defaultValue))
      match es = case es of
        [_, Effect.MoveToZone m] | ObjectRef.InSlot slot <- MoveToZone.ref m -> Monad.mfilter ((== es) . make) (Just slot)
        _ -> Nothing
      named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly "separate them into two piles. an opponent chooses one of those piles. put that pile into your hand and the other into your graveyard" slot]) (Monad.mfilter snd (Scope.exiled s) >>= \(slot, _) -> Monad.guard (Maybe.isNothing (Scope.pile s)) *> Just slot))
      g = Grammar.MkGrammar {Grammar.opens = Grammar.verbatim "separate them into two piles. ", Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
   in Reference.forgetting (Grammar.partial (Just . make) match (Reference.noting (\slot s -> s {Scope.unread = Set.delete slot (Scope.unread s)}) g))

-- | "Choose one of them. Until the end of your next turn, you may play that
-- card", said of cards exiled.
singled :: Grammar Effect
singled =
  let chosenSlot = SlotName.MkSlotName (Text.pack "chosen")
      each pile e =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.ChosenCardFromAmong (amongst (Scope.cards pile) HowMany.one (Filter.And [])),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = chosenSlot,
              ForEach.body = Seq.singleton e,
              ForEach.individually = False,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      entered s = holding Oracle.Filter.Singular chosenSlot s {Scope.pile = fmap (\pile -> pile {Scope.cards = chosenSlot, Scope.left = Just 1}) (Scope.pile s)}
      whole s = Monad.mfilter (\pile -> Scope.act pile == Scope.Exiled && not (Scope.parted pile) && Maybe.isNothing (Scope.sought pile) && Scope.left pile /= Just 1) (Scope.pile s)
      g = Grammar.before "choose one of them. " permitted
   in Reference.forgetting
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens g,
            Grammar.parse = \s t -> do
              pile <- foldMap pure (whole s)
              fmap (\(e, after, rest) -> (each pile e, after {Scope.pile = Scope.pile s}, rest)) (Grammar.parse g (entered s) t),
            Grammar.render = \s e -> do
              pile <- foldMap pure (whole s)
              inner <- case e of
                Effect.ForEach f -> Foldable.toList (ForEach.body f)
                _ -> []
              Monad.guard (each pile inner == e)
              fmap (fmap (\after -> after {Scope.pile = Scope.pile s})) (Grammar.render g (entered s) inner)
          }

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
      -- "A creature card and/or a land card from among them": none or one of each.
      each pile = fmap (ObjectRef.ChosenCardFromAmong . amongst (Scope.cards pile) (HowMany.UpTo (Just (Quantity.Literal 1))))
      both_ =
        Reference.forgetting $
          from
            (\pile (f, g) -> Just (Oracle.Filter.Plural, ObjectRef.AllOf (each pile (f :| [g]))))
            (\pile r -> case r of (Oracle.Filter.Plural, ObjectRef.AllOf refs@(ObjectRef.ChosenCardFromAmong a :| [ObjectRef.ChosenCardFromAmong b])) | each pile (ChosenCardFromAmong.filter a :| [ChosenCardFromAmong.filter b]) == refs -> Just (ChosenCardFromAmong.filter a, ChosenCardFromAmong.filter b); _ -> Nothing)
            (\_ pile -> pile {Scope.parted = True, Scope.left = Nothing, Scope.sought = Nothing})
            (Grammar.both (Grammar.after (Cost.single Noun.Card) " and/or ") (Grammar.after (Cost.single Noun.Card) " from among them"))
   in Grammar.choice (Grammar.partial (\(n, r) -> Just (number n, r)) match (Grammar.admitting (const (admits . fst)) chosen) : (Monad.guard (manner == Allowed) *> [both_]))

-- | "An opponent chooses one of them. Put that card", of a card another player
-- picks to be put somewhere (CR 608.2d).
conceded :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
conceded =
  let picks number = Grammar.partial (\(n, r) -> Monad.guard (numbered n == number) *> Just r) (\r -> case r of ObjectRef.ChosenCardFromAmong c -> Just (ChosenCardFromAmong.count c, r); _ -> Nothing) chosen
      numbered n = if n == HowMany.one then Oracle.Filter.Singular else Oracle.Filter.Plural
      named number = case number of
        Oracle.Filter.Singular -> [Grammar.word "that card", Scope.rarely (Grammar.word "the chosen card")]
        Oracle.Filter.Plural -> [Grammar.word "the chosen cards", Scope.rarely (Grammar.word "those cards")]
      by p r = case r of
        ObjectRef.ChosenCardFromAmong c -> Just (ObjectRef.ChosenCardFromAmong c {ChosenCardFromAmong.chooser = p})
        _ -> Nothing
      pickedBy r = case r of
        ObjectRef.ChosenCardFromAmong c | ChosenCardFromAmong.chooser c /= Reference.you -> Just (ChosenCardFromAmong.chooser c)
        _ -> Nothing
      of_ number =
        Grammar.partial
          (\((p, r), ()) -> fmap ((,) number) (by p r))
          (\(k, r) -> Monad.guard (k == number) *> ((\p own -> ((p, own), ())) <$> pickedBy r <*> by Reference.you r))
          (Grammar.both (Grammar.both (Grammar.after Reference.anOpponent " chooses ") (picks number)) (Grammar.before ". put " (Grammar.choice (named number))))
   in Grammar.choice (fmap of_ [Oracle.Filter.Singular, Oracle.Filter.Plural])

-- | "Put one of them into your hand and the rest into your graveyard".
put :: Manner -> Grammar [Effect]
put = burdened . putAs "put "

-- | "Puts those cards into their graveyard", said of whose library it was.
puts :: Grammar [Effect]
puts = Grammar.admitting (\s _ -> fmap Scope.whose (Scope.pile s) /= Just Reference.you) (putAs "puts " Told)

-- | "That player puts the rest on the bottom of their library in a random
-- order", "that player shuffles", said of whose library it was, or "shuffle the
-- rest into your library", where they still are.
tidied :: Grammar [Effect]
tidied =
  let whom s = Monad.mfilter (/= Reference.you) (fmap Scope.whose (Scope.pile s))
      shuffled :: Grammar PlayerRef.PlayerRef -> Grammar [Effect]
      shuffled = Grammar.embed (pure . Effect.Shuffle) (\es -> case es of [Effect.Shuffle who] -> Just who; _ -> Nothing)
      worded s = Grammar.choice (Grammar.before "that player " puts : foldMap (\who -> [shuffled (Grammar.exactly "that player shuffles" who), Scope.rarely (shuffled (Grammar.exactly "the player shuffles" who))]) (whom s) <> foldMap (const (fmap mine others)) (Monad.mfilter reunited (Scope.pile s)))
      reunited pile = Scope.act pile == Scope.Revealed && Scope.whose pile == Reference.you && Scope.parted pile
      mine literal = Scope.rarely (shuffled (Grammar.exactly ("shuffle " <> literal <> " into your library") Reference.you))
      others = ["the rest", "the rest of the revealed cards", "all other cards revealed this way"]
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that player ", "the player ", "shuffle "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s es -> Grammar.render (worded s) s es}

-- | What is put onto the battlefield, "with a shield counter on it" (CR 122.6).
burdened :: Grammar [Effect] -> Grammar [Effect]
burdened g =
  let put_ (es, counters) = case es of
        [Effect.MoveToZone m]
          | MoveToZone.zone m == Zone.Battlefield,
            Map.null (EntryRiders.counters (MoveToZone.riders m)) ->
              Just [Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.counters = Map.fromList (fmap (\(n, kind) -> (EntryCounter.unconditional kind, n)) counters)}}]
        _ -> Nothing
      part es = case es of
        [Effect.MoveToZone m]
          | counted@(_ : _) <- Map.toList (EntryRiders.counters (MoveToZone.riders m)) ->
              Just ([Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.counters = Map.empty}}], fmap (\(kind, n) -> (n, EntryCounter.kind kind)) counted)
        _ -> Nothing
      laden :: Grammar [Effect]
      laden = Grammar.partial put_ (\es -> Monad.mfilter ((== Just es) . put_) (part es)) (Grammar.both g (Grammar.before " with " (Grammar.after (Grammar.listed "and" Cost.tallied) " on it")))
   in Grammar.choice [g, Grammar.mentioning " counter on it" laden]

putAs :: String -> Manner -> Grammar [Effect]
putAs verb manner =
  let told e = case e of
        Effect.MoveToZone m -> fmap (\number -> (number, MoveToZone.ref m)) [Oracle.Filter.Singular, Oracle.Filter.Plural]
        _ -> []
      became ref = becoming (Just putSlot) . putting ref
      named e s = case e of
        Effect.MoveToZone m | MoveToZone.slot m == Just putSlot -> (holding Oracle.Filter.Singular putSlot s) {Scope.pile = fmap (\pile -> pile {Scope.parted = True, Scope.left = Just 0}) (Scope.pile s)}
        _ -> s
      place (number, ref) =
        Reference.noting named $
          Grammar.embed
            (became ref)
            (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.zone m, (EntryRiders.tapped (MoveToZone.riders m), MoveToZone.placement m)); _ -> Nothing)
            (destination number)
      -- What is left on top is there already, and is arranged where it is.
      topmost = LibraryPlacement.ArrangedBy ArrangedArrival.MkArrangedArrival {ArrangedArrival.position = LibraryPosition.Top, ArrangedArrival.chooser = Reference.you}
      left ref = putting ref (Zone.Library, (TapState.Untapped, topmost))
      settle e = case e of
        Effect.MoveToZone m | Foldable.elem (MoveToZone.ref m) (fmap ObjectRef.InSlot [lookedSlot, shownSlot]), e == left (MoveToZone.ref m) -> arranging (MoveToZone.ref m)
        _ -> e
      unsettle e = case e of
        Effect.Arrange a | e == arranging (Arrange.ref a) -> Just (left (Arrange.ref a))
        _ -> Monad.guard (settle e == e) *> Just e
      -- What is put into a hand, where words after ask whether any was.
      taking =
        let slotted slot e = case e of
              Effect.MoveToZone m | MoveToZone.zone m == Zone.Hand -> Just (Effect.MoveToZone m {MoveToZone.slot = slot})
              _ -> Nothing
            unslotted e = case e of
              Effect.MoveToZone m | MoveToZone.slot m == Just takenSlot -> slotted Nothing e
              _ -> Nothing
         in Reference.noting (\_ s -> s {Scope.pile = fmap (\pile -> pile {Scope.taken = Just takenSlot}) (Scope.pile s)}) . Grammar.partial (slotted (Just takenSlot)) unslotted
      first_ = placed (picked manner : (if manner == Allowed then [] else [held]) <> (Monad.guard (manner == Told) *> [eachOf, rest_, entire]))
      placed subjects = Grammar.embed settle unsettle (Grammar.depending (Grammar.choice subjects) told place)
      first = Grammar.foreseeing [". if you don't, ", "if you didn't put a card into your hand this way"] (Grammar.choice [taking (placed [picked manner]), Grammar.admitting (const (not . handed)) first_]) first_
      handed e = case e of
        Effect.MoveToZone m | ObjectRef.ChosenCardFromAmong _ <- MoveToZone.ref m -> MoveToZone.zone m == Zone.Hand
        _ -> False
      more = Grammar.before " and " (placed [picked Told, rest_])
      one = Grammar.partial (Just . pure) (\es -> case es of [e] -> Just e; _ -> Nothing) first
      two = Grammar.partial (\(a, b) -> Just [a, b]) (\es -> case es of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both first more)
      three =
        Grammar.partial
          (\(a, (b, c)) -> Just [a, b, c])
          (\es -> case es of [a, b, c] -> Just (a, (b, c)); _ -> Nothing)
          (Grammar.both first (Grammar.both (Grammar.before ", " (placed [picked Told])) (Grammar.before ", and " (placed [rest_]))))
      -- A card that can't enter is still not among "the rest", which the slot
      -- holding them all would have it be.
      yielded = Grammar.admitting (const stays) (placed [conceded])
      stays e = case e of
        Effect.MoveToZone m -> MoveToZone.zone m /= Zone.Battlefield
        _ -> True
      other_ = Grammar.partial (\(a, b) -> Just (a : foldMap pure b)) (\es -> case es of [a] -> Just (a, Nothing); [a, b] -> Just (a, Just b); _ -> Nothing) (Grammar.both yielded (Grammar.choice [Grammar.embed Just id (Grammar.before " and " (placed [rest_])), Grammar.exactly "" Nothing]))
   in Grammar.choice (Grammar.before verb (Grammar.choice (one : (if manner == Offered then [] else [two, three]))) : (Monad.guard (manner == Told && verb == "put ") *> [other_]))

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
        Reference.noting (\e s -> maybe s (\slot -> holding (if slot == takenSlot then Oracle.Filter.Singular else Oracle.Filter.Plural) slot s {Scope.pile = fmap (\pile -> pile {Scope.taken = Just slot}) (Scope.pile s)}) (shown e >>= Reveal.slot)) $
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
      numbered = Grammar.embed exiling moved (Grammar.choice (picked manner : held : (Monad.guard (manner == Told) *> [eachOf, rest_, entire])))
      forms = fmap (\number -> held_ number $ Grammar.partial (\(n, e) -> Monad.guard (n == number) *> Just e) (Just . (,) number) numbered) [Oracle.Filter.Singular, Oracle.Filter.Plural]
      -- "The exiled card", whatever is done with the rest meanwhile.
      held_ number = Reference.filling "exiled" slotted (\slot e -> case e of Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}; _ -> e) (\slot _ s -> s {Scope.exiled = Just (slot, number == Oracle.Filter.Plural), Scope.culled = Just (slot, number == Oracle.Filter.Plural)})
      slotted e = case e of
        Effect.MoveToZone m -> MoveToZone.slot m
        _ -> Nothing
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
          Scope.rarely (back parted (subject <> " back on top of your library in any order") id),
          Scope.rarely (back parted (subject <> " back on top of that player's library in any order") not)
        ]
   in Grammar.embed arranging (\e -> case e of Effect.Arrange a -> Just (Arrange.ref a); _ -> Nothing) . Reference.forgetting . Grammar.before "put " $
        Grammar.choice (every False "them" <> (if manner == Told then every True "the rest" else []))

-- | What is asked of the one card looked at: "it's a land card", "it shares a
-- creature type with ~", "you don't put the card into your hand".
condition :: Grammar Condition.Condition
condition =
  let alone pile = Monad.guard (Scope.left pile == Just 1 && not (Scope.parted pile))
      bound pile = Filter.IsBound (Scope.cards pile)
      counting pile fs = Condition.Compares (Compares.MkCompares (Quantity.Count (members pile (Filter.And (bound pile : fs)))) Comparison.AtLeast (Quantity.Literal 1))
      members pile = case Scope.act pile of
        Scope.Exiled -> Count.members Zone.Exile Count.anyone
        Scope.Milled -> Count.members Zone.Graveyard (Scope.whose pile)
        _ -> Count.members Zone.Library (Scope.whose pile)
      asked pile c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (_ : fs) <- Count.Type.filter n, counting pile fs == c -> Just fs
        _ -> Nothing
      -- As it was when it was revealed, whatever has become of it since.
      recalling pile fs = Condition.Compares (Compares.MkCompares (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.AsBound (Scope.cards pile), Count.Type.filter = Noun.conjunction fs, Count.Type.aggregation = Aggregation.Members}) Comparison.AtLeast (Quantity.Literal 1))
      of_ g =
        Grammar.choice
          [ from (\pile fs -> alone pile *> Just (counting pile fs)) (\pile c -> alone pile *> asked pile c) (const id) g,
            Reference.laxly (from (\pile fs -> alone pile *> Just (recalling pile fs)) (\_ _ -> Nothing) (const id) g),
            -- A card is in no other library.
            Reference.laxly (from (\pile fs -> alone pile *> Just (counting pile {Scope.whose = Count.anyone} fs)) (\_ _ -> Nothing) (const id) g)
          ]
      done act = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just act)
      lacking = Grammar.partial (\fs -> Just [Filter.Not (Noun.conjunction fs)]) (\fs -> case fs of [Filter.Not f] -> Just (Noun.conjuncts f); _ -> Nothing)
      described = Grammar.partial (Just . Noun.conjuncts) (\fs -> Monad.guard (not (Foldable.null fs)) *> Just (Noun.conjunction fs)) (Cost.articled Noun.Card)
      -- Nothing is said to share with itself.
      apart s f = Foldable.notElem (Noun.likenessOf f) [Just Anchor.Source, fmap (Anchor.Bound Nothing . Scope.cards) (Scope.pile s)]
      kin = [Filter.Shares Trait.CreatureType (Anchor.Bound Nothing Target.selfSlot)]
      unmoved :: [Grammar [Noun.Conjunct]]
      unmoved = do
        place <- ["into your hand", "onto the battlefield"]
        (name, isHeard) <- [("the card ", id), ("it ", Scope.rarely), ("that card ", Scope.rarely)]
        [isHeard (Grammar.exactly ("you don't put " <> name <> place) [])]
      -- Said of what a player might have revealed and put there.
      none =
        let empty pile = fmap (\slot -> Condition.Compares (Compares.MkCompares (Quantity.BoundCount slot) Comparison.Exactly (Quantity.Literal 0))) (Scope.taken pile)
         in from (\pile () -> empty pile) (\pile c -> Monad.guard (Just c == empty pile)) (const id) (Grammar.choice (Grammar.word "you didn't put a card into your hand this way" : fmap (Scope.rarely . Grammar.word) ["you don't"]))
   in Grammar.choice . (: [none]) . of_ . Grammar.choice $
        [ Grammar.before "it's " described,
          Scope.rarely (Grammar.before "that card is " described),
          Scope.rarely (Grammar.before "the revealed card is " described),
          Grammar.before "it isn't " (lacking described),
          Scope.rarely (Grammar.before "it's not " (lacking described)),
          Scope.rarely (done Scope.Revealed (Grammar.after described " is revealed this way")),
          Scope.rarely (done Scope.Revealed (Grammar.before "you reveal " (Grammar.after described " this way"))),
          Grammar.exactly ("it shares a creature type with " <> Reference.self) kin,
          Grammar.before "it" (Grammar.embed pure (\fs -> case fs of [f] -> Just f; _ -> Nothing) (Grammar.admitting apart (Noun.namedAs " has the same name as " Noun.Card))),
          Grammar.before "it" (Grammar.embed pure (\fs -> case fs of [f] -> Just f; _ -> Nothing) (Grammar.admitting apart (Noun.akinAs " shares " " doesn't share ")))
        ]
          <> unmoved

-- | The opposite of a 'condition', which "otherwise" says after it.
opposite :: Condition.Condition -> Maybe Condition.Condition
opposite c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal 1)) -> case Count.Type.scope n of
    Scope.Type.InZone _
      | Filter.And (bound : fs@(_ : _)) <- Count.Type.filter n ->
          let contrary = case fs of
                [Filter.Not f] -> Noun.conjuncts f
                _ -> [Filter.Not (Noun.conjunction fs)]
           in Just (Condition.Compares (Compares.MkCompares (Quantity.Count n {Count.Type.filter = Filter.And (bound : contrary)}) Comparison.AtLeast (Quantity.Literal 1)))
    Scope.Type.OverBound _ _ -> Just (Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.Exactly (Quantity.Literal 0)))
    _ -> Nothing
  _ -> Nothing

-- | That the card a 'condition' is of is still where it was, whatever it is.
unplaced :: Condition.Condition -> Maybe Condition.Condition
unplaced c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal 1))
    | Scope.Type.InZone _ <- Count.Type.scope n,
      Filter.And (bound : _ : _) <- Count.Type.filter n ->
        Just (Condition.Compares (Compares.MkCompares (Quantity.Count n {Count.Type.filter = Filter.And [bound]}) Comparison.AtLeast (Quantity.Literal 1)))
  _ -> opposite c

-- | The revealed card put elsewhere, its new object held as given, which "it"
-- then is (CR 400.7).
becoming :: Maybe SlotName.SlotName -> Effect -> Effect
becoming slot e = case e of
  Effect.MoveToZone m | MoveToZone.ref m == ObjectRef.InSlot shownSlot, MoveToZone.zone m /= Zone.Library -> Effect.MoveToZone m {MoveToZone.slot = slot}
  _ -> e

-- | One way or the other, the second said of the pile the first was.
either_ :: Grammar a -> String -> Grammar b -> Grammar (a, b)
either_ first literal second =
  let again s after = after {Scope.antecedent = Scope.antecedent s, Scope.called = Scope.called s, Scope.gathered = Scope.gathered s, Scope.plural = Scope.plural s, Scope.pile = Scope.pile s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens first,
          Grammar.parse = \s t -> do
            (a, s1, t1) <- Grammar.parse first s t
            (b, s2, t2) <- Grammar.parse (Grammar.before literal second) (again s s1) t1
            pure ((a, b), s2, t2),
          Grammar.render = \s (a, b) -> do
            (t1, s1) <- Grammar.render first s a
            (t2, s2) <- Grammar.render (Grammar.before literal second) (again s s1) b
            pure (t1 <> t2, s2)
        }

-- | Words that go on to say more of a pile, whether or not they are of a branch.
continued :: Grammar a -> Grammar a
continued = Reference.noting (\_ s -> s {Scope.pile = fmap (\pile -> pile {Scope.contingent = False}) (Scope.pile s)})

-- | Words that say nothing more of a pile there may not be.
settled :: Grammar a -> Grammar a
settled g =
  let entered s = case Scope.pile s of
        Just pile | Scope.contingent pile -> s {Scope.pile = Nothing, Scope.antecedent = filter (\slot -> Foldable.notElem slot [Scope.cards pile, putSlot]) (Scope.antecedent s)}
        _ -> s
   in g {Grammar.parse = Grammar.parse g . entered, Grammar.render = Grammar.render g . entered}

-- | What may be cast or played: "that card", "it", "those cards".
allowed :: Grammar (Oracle.Filter.Number, ObjectRef.ObjectRef)
allowed = Grammar.choice [held, entire]

-- | What is of the number given, alone.
ofNumber :: Oracle.Filter.Number -> Grammar (Oracle.Filter.Number, a) -> Grammar a
ofNumber number = Grammar.partial (\(n, a) -> Monad.guard (n == number) *> Just a) (Just . (,) number)

-- | What a permission is to play or to cast, from which zone, how many of them
-- and of what kind.
type Leave = (PermissionVerb.PermissionVerb, ((GrantZone.GrantZone, ObjectRef.ObjectRef), (Maybe PlayAllowance.PlayAllowance, Noun.Conjunct)))

-- | Who may play what a permission is of.
data Leaver
  = Yours
  | -- | Each card's owner.
    Owners
  | Theirs PlayerRef.PlayerRef
  deriving (Eq, Show)

-- | "You may play that card this turn", "until the end of your next turn, you may
-- cast those cards" (CR 611.2a), said of cards exiled.
permitted :: Grammar Effect
permitted =
  let none = Filter.And []
      make (owned, (duration, (taken, paid))) = do
        let ((verb, ((zone, ref), (most, f))), free) = taken
        player <- case (owned, ref) of
          (Owners, ObjectRef.InSlot slot) -> Just (PlayerRef.HoldersOfBound Holder.Owner Hop.Itself (NonEmpty.singleton slot))
          (Owners, _) -> Nothing
          (Theirs who, _) -> Just who
          (Yours, _) -> Just Reference.you
        Just (granting (\g -> g {GrantPlayFromExile.player = player, GrantPlayFromExile.zone = zone, GrantPlayFromExile.alternativeCost = Monad.guard free *> Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])), GrantPlayFromExile.upTo = most, GrantPlayFromExile.matching = f}) (permission duration verb ref paid))
      granting f e = case e of
        Effect.GrantPlayFromExile g -> Effect.GrantPlayFromExile (f g)
        _ -> e
      match e = case e of
        Effect.GrantPlayFromExile g ->
          Just
            ( case GrantPlayFromExile.player g of PlayerRef.HoldersOfBound {} -> Owners; who | who == Reference.you -> Yours | otherwise -> Theirs who,
              ( GrantPlayFromExile.duration g,
                ( ((GrantPlayFromExile.verb g, ((GrantPlayFromExile.zone g, GrantPlayFromExile.ref g), (GrantPlayFromExile.upTo g, GrantPlayFromExile.matching g))), Maybe.isJust (GrantPlayFromExile.alternativeCost g)),
                  GrantPlayFromExile.spending g
                )
              )
            )
        _ -> Nothing
      exiled = Grammar.admitting (\s _ -> fmap Scope.act (Scope.pile s) == Just Scope.Exiled)
      any_ = Grammar.choice [exiledly banned, elsewhere GrantZone.Graveyard interred, elsewhere GrantZone.AnyPublic milled]
      elsewhere zone within = Grammar.embed ((,) zone . ObjectRef.InSlot) (\(z, r) -> case r of ObjectRef.InSlot slot | z == zone -> Just slot; _ -> Nothing) (Grammar.admitting within (Grammar.choice [Reference.pronoun "that card", Reference.pronoun "it"]))
      -- "Choose target artifact card in your graveyard. You may cast that card
      -- this turn", "mill a card. You may play that card this turn".
      interred s slot = fmap fst (Scope.interred s) == Just slot && Scope.adrift s /= Just slot && Maybe.isNothing (Scope.exiled s)
      milled s slot = Foldable.any (\d -> Scope.done d == slot && Foldable.elem (Text.pack "milled") (Scope.participles d)) (Scope.deeds s)
      exiledly :: Grammar ObjectRef.ObjectRef -> Grammar (GrantZone.GrantZone, ObjectRef.ObjectRef)
      exiledly = Grammar.embed ((,) GrantZone.Exile) (\(z, r) -> Monad.guard (z == GrantZone.Exile) *> Just r)
      banned = Grammar.choice [exiled (ofNumber Oracle.Filter.Singular allowed), unseen False, Reference.inSlot Reference.culled, gone False ["it", "that card"], Scope.rarely (gone False ["the exiled card"])]
      several_ = Grammar.choice [exiled (ofNumber Oracle.Filter.Plural allowed), unseen True, gone True ["them", "those cards"], Scope.rarely (gone True ["those exiled cards", "cards exiled this way"])]
      -- What was exiled from elsewhere, as a target.
      gone many literals = Reference.inSlot (Reference.banished many literals)
      -- What was exiled face down, whatever has been done with the rest since.
      unseen many =
        let named = if many then ["those cards", "the exiled cards"] else ["that card", "it", "the exiled card"]
            scarce = if many then ["them"] else []
            worded s = foldMap (\(slot, number) -> Monad.guard (number == many) *> (fmap (\literal -> Grammar.exactly literal (ObjectRef.InSlot slot)) named <> fmap (\literal -> Scope.rarely (Grammar.exactly literal (ObjectRef.InSlot slot))) scarce)) (Scope.hidden s)
         in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (Grammar.choice (worded s)) s t, Grammar.render = \s r -> Grammar.render (Grammar.choice (worded s)) s r}
      deed =
        Grammar.choice
          [ Grammar.both does (Grammar.choice [Grammar.exactly "" False, Grammar.exactly " without paying its mana cost" True]),
            Grammar.both doing (Grammar.choice [Grammar.exactly "" False, Grammar.exactly " without paying their mana costs" True])
          ]
      does = Grammar.choice [wholly PermissionVerb.Play (Grammar.before "play " any_), wholly PermissionVerb.Cast (Grammar.before "cast " any_), some]
      wholly verb = Grammar.partial (\what -> Just (verb, (what, (Nothing, none)))) (\(v, (what, rest)) -> Monad.guard (v == verb && rest == (Nothing, none)) *> Just what)
      -- "One of those cards", "up to two of those cards" (CR 601.3).
      some :: Grammar Leave
      some =
        let plays = Grammar.partial (fmap PlayAllowance.Plays . Integer.toNatural) (\p -> case p of PlayAllowance.Plays n -> Just (toInteger n); PlayAllowance.EachCardTypeBut _ -> Nothing)
            verbed verb literal = Grammar.partial (\(n, r) -> Just (verb, ((GrantZone.Exile, r), (Just n, none)))) (\(v, ((z, r), (n, f))) -> Monad.guard (v == verb && z == GrantZone.Exile && f == none) *> fmap (\k -> (k, r)) n) (Grammar.before literal (Grammar.both (Grammar.after (plays (Grammar.choice [Grammar.exactly "one" 1, Grammar.before "up to " Number.several])) " of ") several_))
         in Grammar.choice [verbed PermissionVerb.Play "play ", verbed PermissionVerb.Cast "cast "]
      -- Several, whose costs are several.
      doing :: Grammar Leave
      doing =
        Grammar.choice
          [ wholly PermissionVerb.Play (Grammar.before "play " (exiledly several_)),
            wholly PermissionVerb.Cast (Grammar.before "cast " (exiledly several_)),
            Grammar.partial
              (\(f, r) -> Just (PermissionVerb.Cast, ((GrantZone.Exile, r), (Nothing, f))))
              (\(v, ((z, r), (n, f))) -> Monad.guard (v == PermissionVerb.Cast && z == GrantZone.Exile && Maybe.isNothing n) *> Just (f, r))
              (Grammar.before "cast " (Grammar.both (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))) (Grammar.before " from among " several_)))
          ]
      nextly step = Duration.UntilNextStepOf NextStepOf.MkNextStepOf {NextStepOf.step = step, NextStepOf.player = Reference.you, NextStepOf.edge = StepEdge.Begins}
      nextEnd = nextly (Phase.Ending EndingStep.EndStep)
      leading =
        [ ("until end of turn", Duration.UntilEndOfTurn),
          ("until the end of your next turn", Duration.UntilEndOfYourNextTurn),
          ("until your next turn", Duration.UntilNextTurnOf Reference.you),
          ("until end of combat on your next turn", Duration.UntilEndOfCombatOnYourNextTurn),
          ("during your next turn", Duration.DuringYourNextTurn),
          ("until the beginning of your next upkeep", nextly (Phase.Beginning BeginningStep.Upkeep))
        ]
      -- Said in front of it more seldom than after it.
      seldom = [("until your next end step", nextEnd)]
      trailing =
        [ ("this turn", Duration.UntilEndOfTurn),
          ("until the end of your next turn", Duration.UntilEndOfYourNextTurn),
          ("until your next end step", nextEnd),
          ("until you exile another card with " <> Reference.self, Duration.UntilEvent DurationEvent.SourceExiledCard WhileLimit.Unlimited),
          ("for as long as it remains exiled", Duration.Indefinite),
          ("for as long as they remain exiled", Duration.Indefinite)
        ]
          <> Time.whiles
      remaining = Scope.rarely (Grammar.choice (fmap (\what -> Grammar.exactly ("for as long as " <> what <> " exiled") Duration.Indefinite) ["that card remains", "it remains", "those cards remain", "they remain"]))
      may = Grammar.choice [Grammar.exactly "you may " Yours, Grammar.exactly "its owner may " Owners, theirs]
      -- Whoever was told to exile it.
      theirs =
        let named s = Grammar.choice (foldMap (\slot -> fmap (\words_ -> Grammar.exactly words_ (Theirs (PlayerRef.InSlot slot))) ["that player may ", "the player may "]) (Scope.person s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that player may ", "the player may "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s who -> Grammar.render (named s) s who}
      spelled :: [(String, Duration.Duration)] -> Grammar Duration.Duration
      spelled = Grammar.choice . fmap (uncurry Grammar.exactly)
      swapped = Grammar.partial (\(d, (o, x)) -> Just (o, (d, x))) (\(o, (d, x)) -> Just (d, (o, x)))
      before_ = swapped (Grammar.both (Grammar.after (Grammar.choice [spelled leading, Scope.rarely (spelled seldom), remaining]) ", ") (Grammar.both may deed))
      after_ = Grammar.partial (\((o, a), b) -> Just (o, (b, a))) (\(o, (b, a)) -> Just ((o, a), b)) (Grammar.both (Grammar.both may deed) (Grammar.before " " (Grammar.choice [spelled trailing, Scope.rarely (Grammar.exactly "until end of turn" Duration.UntilEndOfTurn)])))
      -- "You may play them this turn without paying their mana costs".
      freely =
        let costless literal g = Grammar.partial (\(x, ()) -> Just (x, True)) (\(x, free) -> Monad.guard free *> Just (x, ())) (Grammar.both g (Grammar.word literal))
         in Scope.rarely $
              Grammar.partial
                (\((o, (d, x)), free) -> Just (o, (d, (x, free))))
                (\(o, (d, (x, free))) -> Just ((o, (d, x)), free))
                (Grammar.choice [costless " without paying its mana cost" (timely does), costless " without paying their mana costs" (timely doing)])
      timely g = Grammar.partial (\((o, a), b) -> Just (o, (b, a))) (\(o, (b, a)) -> Just ((o, a), b)) (Grammar.both (Grammar.both may g) (Grammar.before " " (spelled trailing)))
      shaped = Grammar.partial (\((o, (d, x)), m) -> Just (o, (d, (x, m)))) (\(o, (d, (x, m))) -> Just ((o, (d, x)), m)) (Grammar.both (Grammar.choice [before_, after_, freely]) spendable)
      -- "You may cast it if it's a creature spell", of whichever face is cast.
      suited =
        Grammar.partial
          (\((o, (d, ((v, (w, (n, f))), free))), g) -> Monad.guard (f == none) *> Just (o, (d, (((v, (w, (n, g))), free), ManaSpending.AsProduced))))
          (\(o, (d, (((v, (w, (n, g))), free), m))) -> Monad.guard (g /= none && m == ManaSpending.AsProduced) *> Just ((o, (d, ((v, (w, (n, none))), free))), g))
          (Grammar.both (Grammar.choice [before_, after_]) (Grammar.before " if it's " (Noun.workedOut (Cost.articled Noun.Spell))))
      whole = Grammar.partial make (\e -> Monad.mfilter ((== Just e) . make) (match e))
      -- "You may play it if you control a Kavu", asked whenever it is played.
      -- After what mana may be spent, the condition would be of that.
      gated = Grammar.partial (\(e, c) -> Just (conditioned c e)) (Monad.mfilter (\(e, _) -> produced e) . ungated) (Grammar.both (whole shaped) (Grammar.before " if " Syntax.Condition.condition))
      -- "During any turn you attacked with ~, you may play that card".
      during = Grammar.partial (\(c, e) -> Just (conditioned c e)) (fmap (\(e, c) -> (c, e)) . ungated) (Grammar.both (Grammar.before "during any turn " (Grammar.after (Syntax.Condition.attacked "") ", ")) (whole (Grammar.partial (\(o, x) -> Just (o, (Duration.Indefinite, (x, ManaSpending.AsProduced)))) (\(o, (d, (x, m))) -> Monad.guard (d == Duration.Indefinite && m == ManaSpending.AsProduced) *> Just (o, x)) (Grammar.both may deed))))
      produced e = case e of Effect.GrantPlayFromExile g -> GrantPlayFromExile.spending g == ManaSpending.AsProduced; _ -> True
      conditioned c = granting (\g -> g {GrantPlayFromExile.condition = Just c})
      ungated e = case e of
        Effect.GrantPlayFromExile g | Just c <- GrantPlayFromExile.condition g -> Just (Effect.GrantPlayFromExile g {GrantPlayFromExile.condition = Nothing}, c)
        _ -> Nothing
      living = Grammar.partial (\(e, cost) -> Just (granting (\g -> g {GrantPlayFromExile.alternativeCost = Just cost}) e)) (\e -> case e of Effect.GrantPlayFromExile g | Just cost <- GrantPlayFromExile.alternativeCost g -> Just (granting (\h -> h {GrantPlayFromExile.alternativeCost = Nothing}) e, cost); _ -> Nothing) (Grammar.both (whole shaped) inLife)
      -- "A spell cast this way costs {2} more to cast".
      dearer =
        Grammar.partial
          (\(e, n) -> Just (granting (\g -> g {GrantPlayFromExile.increase = Integer.toNaturalSaturating n}) e))
          (\e -> case e of Effect.GrantPlayFromExile g | GrantPlayFromExile.increase g > 0 -> Just (granting (\h -> h {GrantPlayFromExile.increase = 0}) e, toInteger (GrantPlayFromExile.increase g)); _ -> Nothing)
          (Grammar.both (whole shaped) (Grammar.before ". a spell cast this way costs {" (Grammar.after Grammar.digits "} more to cast")))
      -- The source, exiled to pay the cost (CR 400.7j).
      itself = Grammar.exactly ("you may cast " <> Reference.self <> " for as long as it remains exiled") (permission Duration.Indefinite PermissionVerb.Cast (ObjectRef.InSlot Target.exiledSlot) ManaSpending.AsProduced)
      -- The source, which has died, where you own the card (CR 716.3).
      adventuring = Grammar.exactly "you may cast it from your graveyard as an Adventure until the end of your next turn" (granting (\g -> g {GrantPlayFromExile.zone = GrantZone.Graveyard}) (permission Duration.UntilEndOfYourNextTurn PermissionVerb.CastAsAdventure (ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong Target.becameSlot (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)) False)) ManaSpending.AsProduced))
   in Grammar.choice [whole shaped, whole suited, gated, during, living, dearer, itself, Grammar.admitting (\s _ -> Scope.departed s == Just Target.becameSlot || Foldable.elem Target.becameSlot (Scope.antecedent s)) adventuring]

-- | What is paid for a spell cast so, said in a sentence of its own (CR 118.9).
inLife :: Grammar PermissionCost.PermissionCost
inLife =
  let said who whose rather = Grammar.exactly (". if you cast a spell this way, " <> who <> "pay life equal to " <> whose <> " mana value rather than " <> rather <> " its mana cost") (PermissionCost.PayManaValue ManaValuePayment.Life)
   in Grammar.choice [said "" "its" "pay", Scope.rarely (said "" "its" "paying"), Scope.rarely (said "you " "its" "paying"), Scope.rarely (said "" "that spell's" "pay")]

-- | What mana may be spent to cast what "that spell" is (CR 118.14, CR 609.4b).
spendable :: Grammar ManaSpending.ManaSpending
spendable =
  let spent = ["that spell", "it", "those spells", "them"]
      worded kind literal = fmap (\what -> Grammar.exactly (literal <> what) kind) spent
      colored = worded (ManaSpending.AnyColor ManaFilter.Any)
   in Grammar.choice
        ( Grammar.exactly "" ManaSpending.AsProduced
            : worded ManaSpending.AnyType ", and mana of any type can be spent to cast "
              <> colored ", and you may spend mana as though it were mana of any color to cast "
              <> worded (ManaSpending.AnyColor (ManaFilter.OfType ManaType.Colorless)) ", and you may spend colorless mana as though it were mana of any color to cast "
              <> worded (ManaSpending.AnyColor (ManaFilter.Produced (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow)))) ", and you may spend mana from snow sources as though it were mana of any color to cast "
              <> fmap (Scope.rarely . uncurry Grammar.exactly) separately
              <> fmap Scope.rarely (colored " and you may spend mana as though it were mana of any color to cast " <> worded ManaSpending.AnyType " and mana of any type can be spent to cast " <> worded ManaSpending.AnyType ", and you may spend mana as though it were mana of any type to cast ")
        )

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

-- | The same in a sentence of its own.
separately :: [(String, ManaSpending.ManaSpending)]
separately =
  [ (". if you cast a spell this way, you may spend mana as though it were mana of any color to cast it", ManaSpending.AnyColor ManaFilter.Any),
    (". if you cast a spell this way, you may spend mana as though it were mana of any type to cast it", ManaSpending.AnyType),
    (". if you cast a spell this way, mana of any type can be spent to cast it", ManaSpending.AnyType),
    (". mana of any type can be spent to cast spells this way", ManaSpending.AnyType),
    (". mana of any type can be spent to cast a spell this way", ManaSpending.AnyType),
    (". mana of any type can be spent to cast those spells", ManaSpending.AnyType)
  ]
