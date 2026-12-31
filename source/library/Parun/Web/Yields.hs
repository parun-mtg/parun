{-# LANGUAGE Safe #-}

-- | The abilities a seat always passes for: client settings only, as
-- Parun.Web.Stops are, kept for one game.
module Parun.Web.Yields where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Request as Request
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Stops as Stops

-- | An ability by its source's names and what it is, so every copy of the
-- card has it, from one view to the next.
data Yield = MkYield
  { names :: !(Set.Set CardName.CardName),
    ability :: !StackedAbility.StackedAbility
  }
  deriving (Eq, Ord, Show)

-- | What a seat always passes for, each in words (said).
type Yields = Map.Map Yield Text.Text

-- | The yield an ability on the stack is one of; Nothing for a spell, or
-- where the view doesn't name the ability's source.
yieldOf :: PlayerView.PlayerView -> ObjectView.ObjectView -> Maybe Yield
yieldOf shown o = do
  stacked <- ObjectView.ability o
  which <- AbilityView.ability stacked
  let named = maybe (foldMap Set.singleton (AbilityView.hiddenSource stacked)) Wording.cardNames (AbilityView.source stacked >>= Wording.recalled shown)
  Monad.guard (not (Set.null named))
  Just (MkYield named which)

-- | An ability on the stack in words: its source's name, then its text as
-- `texts` words it (Card.quoted), if it has any.
said :: Map.Map ObjectId.ObjectId [Text.Text] -> PlayerView.PlayerView -> ObjectView.ObjectView -> Text.Text
said texts shown o =
  let source = ObjectView.ability o >>= \a -> Wording.sourceName shown (AbilityView.source a) (AbilityView.hiddenSource a)
   in Text.unwords (Maybe.maybeToList source <> Card.quoted texts shown o)

-- | Whether the seat always passes the request, at a priority: such an ability
-- tops the stack, and it isn't aimed at the seat (Stops.aims).
passes :: Yields -> Request.Request -> Bool
passes yields request = Foldable.or $ do
  shown <- Request.view request
  top <- Maybe.listToMaybe (PlayerView.stack shown)
  yield <- yieldOf shown top
  Just (Map.member yield yields && not (Foldable.any (\pid -> Stops.aims shown pid top) (Stops.chosenFor (Request.question request) shown)))
