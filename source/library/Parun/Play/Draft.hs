{-# LANGUAGE Safe #-}

-- | A booster draft of one set, and how its bots pick: each seat opens a pack,
-- picks a card and passes the rest, until it has picked from three. Pure, so
-- one draft and the same picks always go the same way.
module Parun.Play.Draft where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Parun.Codec.PrintingIdentity as Codec.PrintingIdentity
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Limited as Limited
import qualified Parun.Registry as Registry
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A draft between picks: its seats, the player's first and each next one to
-- the left of the one before.
newtype Draft = MkDraft {seats :: [Seat]}
  deriving (Eq, Show)

data Seat = MkSeat
  { -- | The pack in front of it, less the cards picked from it.
    pack :: [PrintingIdentity.PrintingIdentity],
    -- | Its packs for the rounds to come, the next first.
    unopened :: [[PrintingIdentity.PrintingIdentity]],
    -- | What it has picked, oldest first: its card pool once the draft is over
    -- (CR 905.1d).
    picks :: [PrintingIdentity.PrintingIdentity]
  }
  deriving (Eq, Show)

-- | Which way a round's packs are passed.
data Direction = MkLeft | MkRight
  deriving (Bounded, Enum, Eq, Show)

-- | How many packs each seat opens (CR 905.1a).
count :: Int
count = 3

-- | A draft of these packs, each seat's in the order it opens them, the first
-- open. Every pack of a round holds as many cards, as a set's all do.
new :: [[[PrintingIdentity.PrintingIdentity]]] -> Draft
new = MkDraft . fmap (\packs -> opening (MkSeat [] packs []))

-- | A seat with its next pack open in front of it.
opening :: Seat -> Seat
opening seat = seat {pack = Maybe.fromMaybe [] (Maybe.listToMaybe (unopened seat)), unopened = drop 1 (unopened seat)}

-- | Which round of the draft this is, from 1.
roundNumber :: Draft -> Int
roundNumber draft = count - maybe 0 (Foldable.length . unopened) (Maybe.listToMaybe (seats draft))

-- | Which pick of the round this is, from 1: every pack held as many cards as
-- the player's picks and pack together come to a round.
pickNumber :: Draft -> Int
pickNumber draft = case seats draft of
  you : _ ->
    let r = roundNumber draft
        held = Foldable.length (picks you)
     in held - (r - 1) * div (held + Foldable.length (pack you)) r + 1
  [] -> 1

-- | Every card opened or still to open, wherever it is.
everyCard :: Draft -> [PrintingIdentity.PrintingIdentity]
everyCard = Foldable.concatMap (\seat -> pack seat <> Foldable.concat (unopened seat) <> picks seat) . seats

-- | Which way this round's packs go: left in the first and third, right in
-- the second (CR 905.1b).
direction :: Draft -> Direction
direction draft = if even (roundNumber draft) then MkRight else MkLeft

-- | Whether every card is picked.
over :: Draft -> Bool
over = Foldable.all (\seat -> Foldable.null (pack seat) && Foldable.null (unopened seat)) . seats

-- | The draft after the player picks this card and every bot its own
-- ('choice'), the packs passed on, or the next opened where they have run
-- out. As it was for a card not in the player's pack.
picking :: Cards -> PrintingIdentity.PrintingIdentity -> Draft -> Draft
picking cards mine draft = case seats draft of
  you : bots
    | Foldable.elem mine (pack you) ->
        let after = taking mine you : fmap (\bot -> maybe bot (\card -> taking card bot) (choice cards (pack bot) (picks bot))) bots
         in if Foldable.all (Foldable.null . pack) after
              then MkDraft (fmap opening after)
              else MkDraft (zipWith (\seat passed -> seat {pack = passed}) after (passing (direction draft) (fmap pack after)))
  _ -> draft

-- | A seat with one copy of a card moved from its pack to its picks.
taking :: PrintingIdentity.PrintingIdentity -> Seat -> Seat
taking card seat = seat {pack = List.delete card (pack seat), picks = picks seat <> [card]}

-- | What each seat is passed, of what each passes.
passing :: Direction -> [a] -> [a]
passing way packs = case way of
  MkLeft -> drop (Foldable.length packs - 1) packs <> take (Foldable.length packs - 1) packs
  MkRight -> drop 1 packs <> take 1 packs

-- | The cards of a draft by their printings, each with its rating.
type Cards = Map.Map PrintingIdentity.PrintingIdentity (Integer, Printing.Printing)

-- | These printings' cards, rated by their rarity in a set's boosters. Without
-- those the registry has no card for.
known :: (Monad m) => Registry.Registry m -> Booster.Booster -> [PrintingIdentity.PrintingIdentity] -> m (Either InvalidCorpus.InvalidCorpus Cards)
known registry booster identities =
  let entry printing = fmap (\identity -> (identity, Limited.rated (Limited.rarityIn booster) printing)) (Printing.identity printing)
   in fmap (fmap (Map.fromList . Maybe.mapMaybe entry . Map.keys . fst)) (Limited.pool registry identities)

-- | The card a bot picks from the pack in front of it, by its own picks alone
-- (CR 905.1c): the one worth the most to it ('worth'), then by
-- 'Limited.place'. A card not known is its last choice.
choice :: Cards -> [PrintingIdentity.PrintingIdentity] -> [PrintingIdentity.PrintingIdentity] -> Maybe PrintingIdentity.PrintingIdentity
choice cards front held =
  let two = colors cards held
      number = Foldable.length held + 1
      order identity = fmap (\card -> (Ord.Down (worth number two card), Limited.place card)) (Map.lookup identity cards)
      -- Nothing sorts first, so by its absence before by itself.
      sorted = NonEmpty.sortWith (\identity -> let placed = order identity in (Maybe.isNothing placed, placed))
   in NonEmpty.head . sorted <$> NonEmpty.nonEmpty front

-- | The two colours of a bot's picks: those whose cards' ratings add up to the
-- most, and then with the most cards.
colors :: Cards -> [PrintingIdentity.PrintingIdentity] -> Set.Set Color.Color
colors cards held =
  let ofCard (rating, printing) = Map.fromSet (const (rating, 1 :: Int)) (CardColors.cardColors (Printing.card printing))
      add (a, m) (b, n) = (a + b, m + n)
      sums = Map.unionsWith add (Map.fromSet (const (0, 0)) CardColors.every : fmap ofCard (Maybe.mapMaybe (\identity -> Map.lookup identity cards) held))
   in -- Of colours as good, the earlier of the five.
      Set.fromList (fmap fst (take 2 (List.sortOn (Ord.Down . snd) (Map.toList sums))))

-- | What a rated card is worth to a bot of these colours at this pick, from 1:
-- its rating, and 'bonus' for one it can cast, half that for a colourless one.
worth :: Int -> Set.Set Color.Color -> (Integer, Printing.Printing) -> Rational
worth number two (rating, printing) =
  let card = Printing.card printing
   in toRational rating
        + if Foldable.null (CardColors.castableFaces two card)
          then 0
          else (if Set.null (CardColors.cardColors card) then bonus number / 2 else bonus number)

-- | What a card of a bot's colours is worth to it above its rating: nothing
-- for its first four picks, then 1 at the fifth, rising evenly to 4 at the
-- fifteenth and after.
bonus :: Int -> Rational
bonus number
  | number < 5 = 0
  | otherwise = 1 + 3 * toRational (min 10 (number - 5)) / 10

codec :: Codec.Codec Draft
codec = Fields.object $ MkDraft <$> Fields.required "seats" (Common.list seatCodec) seats

seatCodec :: Codec.Codec Seat
seatCodec =
  let printings = Common.list Codec.PrintingIdentity.codec
   in Fields.object $
        MkSeat
          <$> Fields.required "pack" printings pack
          <*> Fields.required "unopened" (Common.list printings) unopened
          <*> Fields.required "picks" printings picks
