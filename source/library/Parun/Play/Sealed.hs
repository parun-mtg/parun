{-# LANGUAGE Safe #-}

-- | A sealed event's packs and the decks made of them: what each entrant
-- opens, the pool a player starts building from, and the deck a bot builds.
module Parun.Play.Sealed where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Int as Int
import qualified Parun.Play.Booster as Booster
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Registry as Registry
import qualified Parun.Types.Booster as Booster.Type
import qualified Parun.Types.BoosterSheet as BoosterSheet
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | How many packs each entrant opens, in an event of sealed decks.
count :: Int
count = 6

-- | This many packs, which the entrant at this place opens in the event of
-- this key, from boosters whose printings are `coloured` so.
opened :: Int -> (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color) -> Booster.Type.Booster -> Key.Key -> Int -> [[PrintingIdentity.PrintingIdentity]]
opened many coloured booster key i = Tournament.drawn (Tournament.drawing key (Tournament.MkPacks (Int.toNaturalSaturating i))) (Monad.replicateM many (Booster.open coloured booster))

-- | Each printing's colours, of those a set's boosters balance
-- (Booster.drawn).
colouring :: (Monad m) => Registry.Registry m -> Booster.Type.Booster -> m (Either InvalidCorpus.InvalidCorpus (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color))
colouring registry booster =
  let balanced = Foldable.concatMap (Map.keys . Booster.printingsOf) (filter BoosterSheet.balanced (Map.elems (Booster.Type.sheets booster)))
      coloured (held, _) =
        let colours = Map.fromList (fmap (\printing -> (Printing.identity printing, CardColors.cardColors (Printing.card printing))) (Map.keys held))
         in \identity -> Map.findWithDefault Set.empty (Just identity) colours
   in fmap (fmap coloured) (Limited.pool registry balanced)

-- | A deck not begun from this pool: every card of it in the sideboard
-- (CR 100.4b), with the notes of its draft, if any.
unbegun :: Registry.Registry m -> Notes -> Map.Map Printing.Printing Natural.Type.Natural -> Text.Text
unbegun registry noted held = Limited.render registry (Deck.fromCards Map.empty) {Deck.sideboard = held, Deck.draftNotes = Tournament.notesListed noted}

-- | CR 905.2b: what a drafter noted.
type Notes = Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)

-- | The deck a bot builds from these packs of a set, or its picks, with the
-- notes of its draft, if any.
built :: (Monad m) => Registry.Registry m -> Booster.Type.Booster -> Notes -> [[PrintingIdentity.PrintingIdentity]] -> m (Either InvalidCorpus.InvalidCorpus Text.Text)
built registry booster noted packs = do
  pool <- Limited.pool registry (Foldable.concat packs)
  plenty <- Limited.basics registry
  pure ((\(held, _) lands -> Limited.render registry (Limited.build (Limited.rarityIn booster) lands held) {Deck.draftNotes = Tournament.notesListed noted}) <$> pool <*> plenty)

-- | The cards the event keeps that the registry has none of.
missing :: (Monad m) => Registry.Registry m -> Tournament.Tournament -> m (Either InvalidCorpus.InvalidCorpus [PrintingIdentity.PrintingIdentity])
missing registry event = fmap (fmap snd) (Limited.pool registry (Set.toList (Set.fromList (Tournament.cards event))))
