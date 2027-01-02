{-# LANGUAGE Safe #-}

-- | An event: one player and seven bots over three Swiss rounds of matches
-- (Parun.Play.Series), everything random in it drawn from its seed. It holds
-- no engine state, so any build reads one another kept.
module Parun.Play.Tournament where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import Data.Ratio ((%))
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.PrintingIdentity as Codec.PrintingIdentity
import qualified Parun.DeckList as DeckList
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Series as Series
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

data Tournament = MkTournament
  { -- | What everything random in it is drawn from ('drawing').
    seed :: Key.Type.Key,
    kind :: Kind,
    -- | Everyone in it, the player first.
    entrants :: [Entrant],
    -- | How every bot plays.
    bots :: (Difficulty.Difficulty, Persona.Persona),
    -- | Each round paired so far, oldest first, the player's pairing first in
    -- each; none until the player has entered with a deck ('entered'). The
    -- next is paired as one ends, up to 'length''.
    rounds :: [[Pairing]],
    -- | The draft under way, its seats the entrants', which becomes their
    -- packs once it is over ('drafted').
    draft :: Maybe Draft.Draft,
    -- | How many games have been dealt in it ('dealing').
    deals :: Natural.Type.Natural
  }
  deriving (Eq, Show)

-- | Where the entrants' decks come from.
data Kind
  = -- | Each brought one.
    MkConstructed
  | -- | Each opens packs of the set with this code and builds one of them.
    MkSealed Text.Text
  | -- | Each drafts packs of the set with this code and builds one of their
    -- picks.
    MkDraft Text.Text
  deriving (Eq, Show)

data Entrant = MkEntrant
  { -- | What they are called; none for a player who gave no name.
    called :: Maybe Text.Text,
    -- | Their deck's name when they entered.
    deck :: Text.Text,
    -- | Its list then, which every match starts from; the player's as far as
    -- it is built until they enter, and empty for a deck not begun.
    list :: Text.Text,
    -- | The packs they opened, or their picks as one, which make their pool;
    -- none for a deck brought, in a draft under way, or for a bot whose packs
    -- are still to open ('unbuilt').
    packs :: [[PrintingIdentity.PrintingIdentity]],
    -- | CR 905.2b: what they noted as they drafted, a player by their place in
    -- 'entrants'.
    notes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)
  }
  deriving (Eq, Show)

-- | Two entrants, by their places in 'entrants', in one round.
data Pairing = MkPairing
  { one :: Int,
    two :: Int,
    -- | Their match, the first of them its first player.
    series :: Series.Series,
    -- | Their decks as last played in it, sideboarded, by player; none
    -- between two bots.
    lists :: [Text.Text]
  }
  deriving (Eq, Show)

-- | Where an entrant stands.
data Standing = MkStanding
  { -- | Counting from one.
    place :: Natural.Type.Natural,
    -- | Their place in 'entrants'.
    entrant :: Int,
    -- | The matches they have won and lost.
    won :: Natural.Type.Natural,
    lost :: Natural.Type.Natural,
    -- | Three a match won.
    points :: Natural.Type.Natural,
    -- | The Magic Tournament Rules' tiebreakers (appendix C), in the order
    -- they apply: the opponents' match-win percentage, the entrant's
    -- game-win percentage, and the opponents'.
    tiebreakers :: (Rational, Rational, Rational)
  }
  deriving (Eq, Show)

-- | How many enter.
size :: Int
size = 8

-- | How many rounds are played.
length' :: Int
length' = 3

-- | What a draw is for, each its own part of the seed.
data Drawing
  = -- | The bots' decks and names.
    MkField
  | -- | The order that settles what no tiebreaker does.
    MkLots
  | -- | The pairings of this round, from one.
    MkPairings Natural.Type.Natural
  | -- | The matches between bots in this round.
    MkResults Natural.Type.Natural
  | -- | The game dealt after so many.
    MkDeal Natural.Type.Natural
  | -- | The packs of the entrant at this place, or after them all those a
    -- draft may add.
    MkPacks Natural.Type.Natural
  | -- | What a draft leaves to chance.
    MkChance
  deriving (Eq, Show)

-- | The key this is drawn from.
drawing :: Key.Type.Key -> Drawing -> Key.Type.Key
drawing key what =
  let part :: Word.Word64 -> Natural.Type.Natural -> Key.Type.Key
      part which n = Generator.derive (Generator.derive key which) (Natural.toWord64Saturating n)
   in case what of
        MkField -> part 0 0
        MkLots -> part 1 0
        MkPairings n -> part 2 n
        MkResults n -> part 3 n
        MkDeal n -> part 4 n
        MkPacks n -> part 5 n
        MkChance -> part 6 0

-- | What these draws make from that key.
drawn :: Key.Type.Key -> State.State Generator.Type.Generator a -> a
drawn key draws = State.evalState draws (Generator.fromKey key)

-- | An event of these entrants: its first round paired where they brought
-- their decks, else the player's still to build, or the packs they hold
-- still to draft.
new :: Key.Type.Key -> Kind -> (Difficulty.Difficulty, Persona.Persona) -> [Entrant] -> Tournament
new key kind' bots' everyone =
  let event = MkTournament key kind' everyone bots' [] Nothing 0
   in case kind' of
        MkConstructed -> paired event
        MkSealed _ -> event
        MkDraft _ -> event {draft = Just (Draft.new (fmap packs everyone)), entrants = fmap (\entrant' -> entrant' {packs = []}) everyone}

-- | An event with these packs for its draft's abilities to add
-- ('Draft.spare'), its draft's chance drawn from its seed.
stocked :: [[PrintingIdentity.PrintingIdentity]] -> Tournament -> Tournament
stocked extra event = event {draft = fmap (\now -> now {Draft.spare = extra, Draft.key = drawing (seed event) MkChance}) (draft event)}

-- | The set an event's packs are of, by its code; none where decks are
-- brought.
setOf :: Kind -> Maybe Text.Text
setOf kind' = case kind' of
  MkConstructed -> Nothing
  MkSealed set -> Just set
  MkDraft set -> Just set

-- | Whether the player's deck is still to build, any draft over.
building :: Tournament -> Bool
building event = Foldable.null (rounds event) && Maybe.isNothing (draft event)

-- | The event with its draft gone on so far as this, each entrant's picks
-- their pool once it is over; as it was with no draft under way.
drafted :: Draft.Draft -> Tournament -> Tournament
drafted now event
  | Maybe.isNothing (draft event) = event
  | Draft.over now = event {draft = Nothing, entrants = zipWith (\entrant' seat -> entrant' {packs = [Draft.picks seat], notes = Draft.notes seat}) (entrants event) (Draft.seats now)}
  | otherwise = event {draft = Just now}

-- | Every card the event keeps.
cards :: Tournament -> [PrintingIdentity.PrintingIdentity]
cards event = Foldable.concatMap (Foldable.concat . packs) (entrants event) <> foldMap Draft.everyCard (draft event)

-- | The event with the player's deck built so far this list; as it was once
-- they have entered with it.
rebuilt :: Text.Text -> Tournament -> Tournament
rebuilt listed event = if building event then entrantChanged 0 (\you -> you {list = listed}) event else event

-- | The event entered with the player's deck as it is, its first round
-- paired; as it was if they already had.
entered :: Tournament -> Tournament
entered event = if building event then paired event else event

-- | The bot the player is to meet whose deck is still to build, by its place
-- in 'entrants'.
unbuilt :: Tournament -> Maybe Int
unbuilt event = do
  (_, yours) <- current event
  bot <- entrantAt event (two yours)
  two yours <$ Monad.guard (Text.null (list bot))

-- | The event with the deck of the bot the player is to meet built: the packs
-- it opened, and its list, with which their match starts. As it was where that
-- is built already ('unbuilt').
built :: [[PrintingIdentity.PrintingIdentity]] -> Text.Text -> Tournament -> Tournament
built opened listed event = case (unbuilt event, List.unsnoc (rounds event)) of
  (Just bot, Just (before, yours : others)) ->
    let after = entrantChanged bot (\entrant' -> entrant' {list = listed, packs = opened}) event
     in after {rounds = before <> [begun after (one yours, two yours) : others]}
  _ -> event

-- | The event with the entrant at this place in 'entrants' changed.
entrantChanged :: Int -> (Entrant -> Entrant) -> Tournament -> Tournament
entrantChanged i change event = event {entrants = zipWith (\j -> if i == j then change else id) [0 ..] (entrants event)}

-- | The event with its next round paired, if it has one: each pairing
-- equally likely, of those in which nobody meets an opponent twice and the
-- fewest wins lie between opponents.
paired :: Tournament -> Tournament
paired event
  | Foldable.length (rounds event) >= length' = event
  | otherwise =
      let wins = Map.fromList (fmap (\s -> (entrant s, toInteger (won s))) (standings event))
          winsOf i = Map.findWithDefault 0 i wins
          met = Set.fromList (fmap (\p -> (one p, two p)) (Foldable.concat (rounds event)))
          every = matchings [0 .. Foldable.length (entrants event) - 1]
          fresh = filter (Foldable.all (\pair -> Set.notMember pair met)) every
          gap pairs = Foldable.sum (fmap (\(a, b) -> abs (winsOf a - winsOf b)) pairs)
          -- Eight players always have one over three rounds.
          among = if Foldable.null fresh then every else fresh
          closest = filter ((== Foldable.minimum (fmap gap among)) . gap) among
          number = Natural.length (rounds event) + 1
       in case NonEmpty.nonEmpty closest of
            Nothing -> event
            Just options -> event {rounds = rounds event <> [fmap (begun event) (drawn (drawing (seed event) (MkPairings number)) (Generator.pick options))]}

-- | The match of these two, by their places in 'entrants', not begun: the
-- player's from the decks they entered with.
begun :: Tournament -> (Int, Int) -> Pairing
begun event (a, b)
  | a == 0 = let held = zipWith (<>) (listsOf event [a, b]) [passersIn event a b 1, passersIn event b a 0] in MkPairing a b (Series.new held) held
  | otherwise = MkPairing a b (Series.new []) []

-- | The draft notes a deck list says in every match: all but those of a
-- player, who may not be in it ('passersIn').
notesListed :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote) -> Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)
notesListed =
  let names note = case note of
        DraftNote.Player _ -> False
        _ -> True
   in Map.filter (not . Seq.null) . fmap (Seq.filter names)

-- | The lines a list ends with in a match against this opponent, for each card
-- the entrant noted them for: the opponent by the seat they take in it, from 0
-- (Cogwork Tracker).
passersIn :: Tournament -> Int -> Int -> Natural.Type.Natural -> Text.Text
passersIn event i opponent seat =
  let noted = DraftNote.Player (PlayerId.MkPlayerId (Int.toNaturalSaturating opponent))
      named = Map.keys (Map.filter (Foldable.elem noted) (foldMap notes (entrantAt event i)))
      line name = CardName.unwrap name <> Text.pack (" {player: " <> show (seat + 1) <> "}")
   in if Foldable.null named then Text.empty else Text.unlines (Text.empty : DeckList.heading DeckList.DraftNotes : fmap line named)

-- | The deck lists these entrants entered with.
listsOf :: Tournament -> [Int] -> [Text.Text]
listsOf event = fmap (foldMap list . entrantAt event)

-- | The entrant at this place in 'entrants'.
entrantAt :: Tournament -> Int -> Maybe Entrant
entrantAt event i = Maybe.listToMaybe (drop i (entrants event))

-- | Every way to split these into pairs, each pair, and the pairs, in the
-- order given; an odd one is left out.
matchings :: [a] -> [[(a, a)]]
matchings among = case among of
  first : rest@(_ : _) -> do
    (before, other : after) <- fmap (\n -> splitAt n rest) [0 .. Foldable.length rest - 1]
    ((first, other) :) <$> matchings (before <> after)
  _ -> [[]]

-- | The player's match still to win, if any, and its round, from one.
current :: Tournament -> Maybe (Natural.Type.Natural, Pairing)
current event = do
  (_, pairings) <- List.unsnoc (rounds event)
  yours <- Maybe.listToMaybe pairings
  (Natural.length (rounds event), yours) <$ Monad.guard (Series.undecided (series yours))

-- | Whether every round is played.
finished :: Tournament -> Bool
finished event = Foldable.length (rounds event) >= length' && Maybe.isNothing (current event)

-- | Whether the event waits on this game of the player's match in this
-- round, both counted from one: not one it has counted.
awaits :: Natural.Type.Natural -> Natural.Type.Natural -> Tournament -> Bool
awaits round' game event = case current event of
  Just (at, yours) -> at == round' && Series.number (series yours) == game
  Nothing -> False

-- | The event once this game of the player's, in this round, came out so,
-- `picked` the seat drawn to choose who played first, if one was, the match
-- going on from `started` (Series.started) and `played`, the lists last played;
-- as it was where it does not wait on that game ('awaits'). As the match ends
-- the bots' matches of the round are drawn, and the next round is paired.
report :: Natural.Type.Natural -> Natural.Type.Natural -> Maybe PlayerId.PlayerId -> Series.Outcome -> [Text.Text] -> [Text.Text] -> Tournament -> Tournament
report round' game picked outcome started played event
  | not (awaits round' game event) = event
  | otherwise = case List.unsnoc (rounds event) of
      Just (before, yours : others) ->
        let after = (Series.after picked outcome (series yours)) {Series.started = started}
            counted = yours {series = after, lists = played}
         in if Series.undecided after
              then event {rounds = before <> [counted : others]}
              else paired event {rounds = before <> [counted : drawn (drawing (seed event) (MkResults round')) (traverse simulated others)]}
      _ -> event

-- | A match between two bots, each game a fair coin's.
simulated :: (Monad m) => Pairing -> State.StateT Generator.Type.Generator m Pairing
simulated pairing
  | Series.undecided (series pairing) = do
      side <- Generator.between 0 1
      let games = series pairing
      simulated pairing {series = games {Series.winners = Series.winners games |> Just (PlayerId.MkPlayerId side)}}
  | otherwise = pure pairing

-- | The key of the next game dealt, and the event with it dealt: a game
-- dealt again is another game.
dealing :: Tournament -> (Key.Type.Key, Tournament)
dealing event = (drawing (seed event) (MkDeal (deals event)), event {deals = deals event + 1})

-- | An entrant's matches played out, each as the opponent, the entrant's
-- place in the match, and the match.
playedBy :: Tournament -> Int -> [(Int, PlayerId.PlayerId, Series.Series)]
playedBy event i = do
  pairing <- Foldable.concat (rounds event)
  Monad.guard (not (Series.undecided (series pairing)))
  ((two pairing, PlayerId.MkPlayerId 0, series pairing) <$ Monad.guard (one pairing == i))
    <> ((one pairing, PlayerId.MkPlayerId 1, series pairing) <$ Monad.guard (two pairing == i))

-- | A percentage as a tiebreaker counts it: at least a third.
floored :: Rational -> Rational
floored = max (1 % 3)

-- | An entrant's match-win percentage.
matchWins :: Tournament -> Int -> Rational
matchWins event i =
  let matches = playedBy event i
      won' = filter (\(_, side, games) -> Series.winner games == Just side) matches
   in floored (share (Foldable.length won') (Foldable.length matches))

-- | An entrant's game-win percentage: three points a game won and one a game
-- drawn, of three a game.
gameWins :: Tournament -> Int -> Rational
gameWins event i =
  let games = foldMap (\(_, side, s) -> fmap ((,) side) (Foldable.toList (Series.winners s))) (playedBy event i)
      worth (side, winner) = case winner of
        Nothing -> 1
        Just pid -> if pid == side then 3 else 0
   in floored (share (Foldable.sum (fmap worth games)) (3 * Foldable.length games))

-- | So many of so many; none of none is nothing.
share :: Int -> Int -> Rational
share part whole = if whole == 0 then 0 else toInteger part % toInteger whole

-- | Every entrant where they stand, first place first: by points, then each
-- tiebreaker, then the lots drawn for the event.
standings :: Tournament -> [Standing]
standings event =
  let everyone = [0 .. Foldable.length (entrants event) - 1]
      lots = Map.fromList (zip (drawn (drawing (seed event) MkLots) (Generator.shuffle everyone)) [0 :: Int ..])
      averaged f opponents = if Foldable.null opponents then floored 0 else Foldable.sum (fmap f opponents) / toRational (Foldable.length opponents)
      standing i =
        let matches = playedBy event i
            opponents = fmap (\(other, _, _) -> other) matches
            won' = Int.toNaturalSaturating (Foldable.length (filter (\(_, side, games) -> Series.winner games == Just side) matches))
         in MkStanding
              { place = 0,
                entrant = i,
                won = won',
                lost = Natural.length matches - won',
                points = 3 * won',
                tiebreakers = (averaged (matchWins event) opponents, gameWins event i, averaged (gameWins event) opponents)
              }
      order s = (Ord.Down (points s), Ord.Down (tiebreakers s), Map.lookup (entrant s) lots)
   in zipWith (\n s -> s {place = n}) [1 ..] (List.sortOn order (fmap standing everyone))

codec :: Codec.Codec Tournament
codec =
  Fields.object $
    MkTournament
      <$> Fields.required "seed" Draft.keyCodec seed
      <*> Fields.required "kind" kindCodec kind
      <*> Fields.required "entrants" (Common.list entrantCodec) entrants
      <*> ( (,)
              <$> Fields.required "difficulty" Arm.enum (fst . bots)
              <*> Fields.required "persona" Arm.enum (snd . bots)
          )
      <*> Fields.required "rounds" (Common.list (Common.list pairingCodec)) rounds
      <*> Fields.defaulted "draft" Nothing (Common.maybe Draft.codec) draft
      <*> Fields.required "deals" Common.natural deals

-- | A kind alone is its bare tag, as an event kept before any other was.
kindCodec :: Codec.Codec Kind
kindCodec =
  let tagOf x = case x of
        MkConstructed -> "MkConstructed"
        MkSealed _ -> "MkSealed"
        MkDraft _ -> "MkDraft"
   in Arm.keyed
        tagOf
        [ Arm.nullary "MkConstructed" MkConstructed,
          Arm.payload "MkSealed" Common.text MkSealed (\x -> case x of MkSealed set -> Just set; MkConstructed -> Nothing; MkDraft _ -> Nothing),
          Arm.payload "MkDraft" Common.text MkDraft (\x -> case x of MkDraft set -> Just set; MkConstructed -> Nothing; MkSealed _ -> Nothing)
        ]

entrantCodec :: Codec.Codec Entrant
entrantCodec =
  Fields.object $
    MkEntrant
      <$> Fields.required "called" (Common.maybe Common.text) called
      <*> Fields.required "deck" Common.text deck
      <*> Fields.required "list" Common.text list
      <*> Fields.defaulted "packs" [] (Common.list (Common.list Codec.PrintingIdentity.codec)) packs
      <*> Fields.defaulted "notes" Map.empty Draft.notesCodec notes

pairingCodec :: Codec.Codec Pairing
pairingCodec =
  Fields.object $
    MkPairing
      <$> Fields.required "one" Draft.index one
      <*> Fields.required "two" Draft.index two
      <*> Fields.required "series" Series.codec series
      <*> Fields.required "lists" (Common.list Common.text) lists
