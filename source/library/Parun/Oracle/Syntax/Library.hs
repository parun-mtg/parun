{-# LANGUAGE Safe #-}

-- Cards put into a library: shuffled in (CR 701.24), put on top or on the bottom
-- of it out of a hand, or beneath its top cards (CR 401.7); and its top card
-- manifested or cloaked (CR 701.40, CR 701.58).
module Parun.Oracle.Syntax.Library where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Reference.Grammar

type Effect = Pile.Effect

-- | The slots the cards moved and the card turned face down are held in, which
-- no words name.
movedSlot, faceDownSlot :: SlotName.SlotName
movedSlot = SlotName.MkSlotName (Text.pack "moved")
faceDownSlot = SlotName.MkSlotName (Text.pack "manifested")

-- | Whose hand or graveyard a player's own is.
scopeOf :: PlayerRef.PlayerRef -> Maybe ZoneScope.ZoneScope
scopeOf who = case who of
  PlayerRef.InSlot slot -> Just (ZoneScope.InSlot slot)
  PlayerRef.Relative relation -> Just (ZoneScope.Scoped (PlayerScope.Related relation))
  _ -> Nothing

-- | A player's verb, "shuffle" or "shuffles", and their possessive.
verb, their :: PlayerRef.PlayerRef -> String -> String
verb who base = if who == Reference.you then base <> " " else base <> "s "
their who rest = (if who == Reference.you then "your " else "their ") <> rest

-- | What a player does with their own library: "shuffles their graveyard into
-- their library", "put a card from your hand on top of your library".
performs :: PlayerRef.PlayerRef -> [Grammar Effect]
performs who = [shuffles who, stows who, facesDown who]

-- | "Shuffle your hand and graveyard into your library" (CR 701.24d).
shuffles :: PlayerRef.PlayerRef -> Grammar Effect
shuffles who =
  let into slot =
        Grammar.embed
          (\ref -> Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just who, ShuffleIntoLibrary.ref = ref, ShuffleIntoLibrary.slot = slot})
          (\e -> case e of Effect.ShuffleIntoLibrary s -> Just (ShuffleIntoLibrary.ref s); _ -> Nothing)
      own scope =
        let graveyard f = ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = scope, EachCardInGraveyard.filter = f}
            everything = graveyard (Filter.And [])
         in [ into Nothing $
                Grammar.choice
                  [ Grammar.exactly (their who "graveyard") everything,
                    Grammar.exactly (their who "hand") (handOf scope),
                    Grammar.exactly (their who "hand and graveyard") (ObjectRef.AllOf (handOf scope :| [everything]))
                  ],
              -- What is counted after: "then draw that many cards".
              counting who movedSlot . into (Just movedSlot) $
                Grammar.choice
                  [ Grammar.exactly ("the cards from " <> their who "hand") (handOf scope),
                    Grammar.choice (fmap (Return.all_ scope (" from " <> their who "graveyard")) (reverse numbers))
                  ]
            ]
      targeted = case who of
        PlayerRef.Relative PlayerRelation.You -> fmap (Reference.targetCard PlayerRelation.You) numbers
        PlayerRef.InSlot slot -> fmap (Reference.targetCardIn (ZoneScope.InSlot slot) Nothing " from their graveyard") numbers
        _ -> []
      numbers = [Oracle.Filter.Singular, Oracle.Filter.Plural]
   in Reference.forgetting . Grammar.before (verb who "shuffle") . flip Grammar.after (" into " <> their who "library") . Grammar.choice $
        into Nothing (Reference.inSlot (Grammar.choice targeted)) : foldMap own (scopeOf who)

handOf :: ZoneScope.ZoneScope -> ObjectRef.ObjectRef
handOf scope = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = scope, EachCardInHiddenZone.filter = Nothing}

-- | Words after which "that many" is how many cards were moved, each of several
-- players' own to them.
counting :: PlayerRef.PlayerRef -> SlotName.SlotName -> Grammar a -> Grammar a
counting who slot =
  let each = Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.BeforeMove slot, Count.Type.filter = Filter.HeldByRecipient Holder.Owner, Count.Type.aggregation = Aggregation.Members}
      several = case who of
        PlayerRef.Relative relation -> relation /= PlayerRelation.You
        _ -> False
   in Reference.noting (\_ s -> s {Scope.much = Just (if several then each else Quantity.BoundCount slot)})

-- | "Put two cards from your hand on top of your library in any order", "puts the
-- cards in their hand on the bottom of their library in any order" (CR 401.4).
stows :: PlayerRef.PlayerRef -> Grammar Effect
stows who =
  let moved slot (ref, end) = held slot (Pile.putting ref (Zone.Library, (TapState.Untapped, LibraryPlacement.Stated end)))
      match e = case e of
        Effect.MoveToZone m | LibraryPlacement.Stated end <- MoveToZone.placement m -> Just (MoveToZone.ref m, end)
        _ -> Nothing
      chosen n f = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = who, ChosenCardInHand.filter = f, ChosenCardInHand.count = n, ChosenCardInHand.onePer = Nothing}
      picked = Grammar.embed (uncurry chosen) (\r -> case r of ObjectRef.ChosenCardInHand c -> Just (ChosenCardInHand.count c, ChosenCardInHand.filter c); _ -> Nothing)
      one = picked (Grammar.partial (\f -> Just (HowMany.one, f)) (\(n, f) -> Monad.guard (n == HowMany.one) *> Just f) (Cost.articled Noun.Card))
      exact = Grammar.embed (HowMany.Exactly . Quantity.Literal) (\n -> case n of HowMany.Exactly (Quantity.Literal k) -> Just k; _ -> Nothing) Number.several
      many = picked (Grammar.both (Grammar.after exact " ") (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)))
      every = Grammar.choice (foldMap (\scope -> [Grammar.exactly ("the cards in " <> their who "hand") (handOf scope)]) (scopeOf who) <> [Reference.laxly (Grammar.exactly "the cards in your hand" ObjectRef.EachCardInYourHand)])
      ends order =
        Grammar.choice
          [ Grammar.exactly (" on top of " <> their who ("library" <> order)) LibraryPosition.Top,
            Grammar.exactly (" on the bottom of " <> their who ("library" <> order)) LibraryPosition.Bottom
          ]
      ordered = " in any order"
      from = " from " <> their who "hand"
   in Reference.forgetting . Grammar.before (verb who "put") $
        Grammar.choice
          [ Grammar.embed (moved Nothing) match (Grammar.both (Grammar.after one from) (ends "")),
            Grammar.embed (moved Nothing) match (Grammar.both (Grammar.after many from) (ends ordered)),
            counting who movedSlot (Grammar.embed (moved (Just movedSlot)) match (Grammar.both every (ends ordered)))
          ]

held :: Maybe SlotName.SlotName -> Effect -> Effect
held slot e = case e of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
  _ -> e

-- | Cards put onto the battlefield manifested, under your control (CR 701.40a).
manifested :: ObjectRef.ObjectRef -> Effect
manifested ref = case Pile.putting ref (Zone.Battlefield, (TapState.Untapped, LibraryPlacement.defaultValue)) of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.faceDown = Just FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.Manifested, FaceDownState.listed = FaceDownCharacteristics.defaultValue, FaceDownState.turnsUpBefore = Set.empty}}}
  e -> e

-- | "Manifest the top card of your library", "cloaks the top card of their
-- library" (CR 701.40a, CR 701.58a), after which "it" is the permanent.
facesDown :: PlayerRef.PlayerRef -> Grammar Effect
facesDown who =
  let theirs = if who == Reference.you then Pile.whoseLibrary else Grammar.exactly (their who "library") who
      refOf e = case e of
        Effect.MoveToZone m -> Just (MoveToZone.ref m)
        _ -> Nothing
      turned ref = case manifested ref of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = Just faceDownSlot, MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.under = if who == Reference.you then EntryRiders.under (MoveToZone.riders m) else EntryController.EachOwner}}
        e -> e
      cloaked = Effect.Cloak Cloak.MkCloak {Cloak.player = who, Cloak.cards = Nothing, Cloak.shuffled = False, Cloak.tapped = TapState.Untapped, Cloak.slot = Just faceDownSlot}
      named ref s = s {Scope.antecedent = [faceDownSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = number ref == Oracle.Filter.Plural}
      number ref = if ref == Just (topOf 1) then Oracle.Filter.Singular else Oracle.Filter.Plural
      topOf = Pile.topOf who . Quantity.Literal
   in Grammar.choice
        [ Reference.noting (named . refOf) (Grammar.embed turned refOf (Grammar.before (verb who "manifest") (Pile.topCards theirs))),
          Reference.noting (\_ -> named (Just (topOf 1))) (Grammar.exactly (verb who "cloak" <> "the top card of " <> their who "library") cloaked)
        ]

-- | "Put ~ and each creature it's blocking on top of their owners' libraries,
-- then those players shuffle" (CR 701.24a).
joined :: Grammar [Effect]
joined =
  let make r =
        [ held (Just movedSlot) (Pile.putting r (Zone.Library, (TapState.Untapped, LibraryPlacement.Stated LibraryPosition.Top))),
          Effect.Shuffle (PlayerRef.HoldersOfBound Holder.Owner Hop.Itself (movedSlot :| []))
        ]
      match es = case es of
        Effect.MoveToZone m : _ | ObjectRef.AllOf (a :| [b]) <- MoveToZone.ref m -> Just (a, b)
        _ -> Nothing
      other = Grammar.choice [Reference.inSlot (Reference.targetPermanent Oracle.Filter.Singular), Reference.every "each " Oracle.Filter.Singular]
      shuffled = Grammar.choice [Grammar.word ", then those players shuffle", Scope.rarely (Grammar.word ", then those players shuffle their libraries")]
   in Reference.forgetting
        . Grammar.embed (\(a, b) -> make (ObjectRef.AllOf (a :| [b]))) match
        . Grammar.partial (Just . fst) (\r -> Just (r, ()))
        $ Grammar.both (Grammar.before "put " (Grammar.after (Grammar.both (Grammar.after (Reference.inSlot Reference.source) " and ") other) " on top of their owners' libraries")) shuffled

-- | "Shuffle ~ into its owner's library", "put target creature into its owner's
-- library second from the top".
returned :: Grammar Effect
returned =
  let object = Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])
      -- What the source became as it left (CR 400.7), which its name then means.
      fallen = Grammar.admitting (\s _ -> Scope.departed s == Just Target.selfSlot) (Grammar.exactly Reference.self (ObjectRef.InSlot Target.becameSlot))
      -- What was exiled to pay the cost (CR 400.7j).
      paid = Grammar.admitting (\s _ -> Scope.banishing s) (Grammar.exactly "the exiled card" (ObjectRef.InSlot Target.exiledSlot))
      -- The card it became in your graveyard.
      buried = Grammar.admitting (\s slot -> Scope.interred s == Just (slot, True)) (Reference.pronoun "it")
      mine = Grammar.admitting (\s slot -> slot == Target.becameSlot && Scope.departed s == Just Target.selfSlot) (Reference.pronoun "it")
   in Reference.noting owned . Reference.forgetting $
        Grammar.choice
          [ intoOwners (Grammar.before "shuffle " (Grammar.after (Grammar.choice [Reference.preferring fallen object, Reference.inSlot (Reference.targetCard PlayerRelation.AnyPlayer Oracle.Filter.Singular), paid]) " into its owner's library")),
            hostInto (Grammar.before "shuffle " (Grammar.after Reference.hosting " into its owner's library")),
            beneath (Grammar.both (Grammar.before "put " (Grammar.after object " into its owner's library ")) nth),
            beneath (Grammar.both (Grammar.before "put " (Grammar.after (Reference.inSlot (Grammar.choice [mine, buried])) " into your library ")) nth)
          ]

-- | "Its owner shuffles it into their library", "target creature's owner puts it
-- on their choice of the top or bottom of their library".
owners :: Grammar Effect
owners =
  let target = Reference.targetPermanent Oracle.Filter.Singular
      object =
        Reference.inSlot $
          Grammar.choice
            [ Grammar.after (Grammar.choice [Reference.source, target]) "'s owner ",
              Grammar.after (Reference.pronoun "its") " owner ",
              Grammar.before "the owner of " (Grammar.after target " ")
            ]
      placed = Grammar.embed (\(ref, placement) -> Pile.putting ref (Zone.Library, (TapState.Untapped, placement))) (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.placement m); _ -> Nothing)
   in Reference.noting owned . Reference.forgetting $
        Grammar.choice
          [ intoOwners (Grammar.after object "shuffles it into their library"),
            placed (Grammar.both object (Grammar.exactly "puts it on their choice of the top or bottom of their library" (LibraryPlacement.EndChosenBy Nothing))),
            placed (Grammar.both object (Grammar.exactly "puts it into their library second from the top or on the bottom" (LibraryPlacement.BeneathOrBottom (Quantity.Literal 1)))),
            beneath (Grammar.both (Grammar.after object "puts it into their library ") nth)
          ]

-- | "That player" after it, whose library it was put into.
owned :: Effect -> Scope.Scope -> Scope.Scope
owned e s =
  let whom ref = case ref of
        ObjectRef.InSlot slot -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot), Scope.person = Nothing}
        _ -> s
   in case e of
        Effect.ShuffleIntoLibrary x -> whom (ShuffleIntoLibrary.ref x)
        Effect.MoveToZone m -> whom (MoveToZone.ref m)
        _ -> s

intoOwners :: Grammar ObjectRef.ObjectRef -> Grammar Effect
intoOwners =
  Grammar.embed
    (\ref -> Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Nothing, ShuffleIntoLibrary.ref = ref, ShuffleIntoLibrary.slot = Nothing})
    (\e -> case e of Effect.ShuffleIntoLibrary s -> Just (ShuffleIntoLibrary.ref s); _ -> Nothing)

-- | 'intoOwners', of what the source is attached to, whose owner shuffles even if
-- it is gone (CR 701.24d).
hostInto :: Grammar ObjectRef.ObjectRef -> Grammar Effect
hostInto =
  Grammar.embed
    (\ref -> Effect.ShuffleIntoLibrary ShuffleIntoLibrary.MkShuffleIntoLibrary {ShuffleIntoLibrary.library = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Host Target.selfSlot), ShuffleIntoLibrary.ref = ref, ShuffleIntoLibrary.slot = Nothing})
    (\e -> case e of Effect.ShuffleIntoLibrary s -> Just (ShuffleIntoLibrary.ref s); _ -> Nothing)

beneath :: Grammar (ObjectRef.ObjectRef, Integer) -> Grammar Effect
beneath =
  Grammar.embed
    (\(ref, n) -> Pile.putting ref (Zone.Library, (TapState.Untapped, LibraryPlacement.Beneath (Quantity.Literal n))))
    (\e -> case e of Effect.MoveToZone m | LibraryPlacement.Beneath (Quantity.Literal n) <- MoveToZone.placement m -> Just (MoveToZone.ref m, n); _ -> Nothing)

-- | "Second from the top", which is beneath one card.
nth :: Grammar Integer
nth = Grammar.spelled (Foldable.concatMap (\n -> fmap (\w -> (w <> Text.pack " from the top", n - 1)) (Prose.ordinal n)) [2 .. 10])
