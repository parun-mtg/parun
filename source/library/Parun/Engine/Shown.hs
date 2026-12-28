{-# LANGUAGE Safe #-}

-- | Which hidden cards a player effect shows, and to whom (Parun.Types.Shows).
-- Below Parun.Engine.Exile, whose look permission a standing grant is one of.
module Parun.Engine.Shown where

import qualified Data.Foldable as Foldable
import qualified Data.Map as Map
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.Zone as Zone

-- | CR 401.5 / 400.2 / 406.3 / 708.5: does a player effect show this player a
-- hand, a top card, a face-down creature or a card exiled with its source? With
-- no player, does one show it to everyone?
shownTo :: [PlayerEffect.PrintedRow] -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
shownTo printed viewer oid gs =
  let holder = if Game.zoneOf oid gs == Just Zone.Battlefield then View.controllerOf oid gs else fmap Object.owner (Game.lookupObject oid gs)
      reaches (row, grant) = case Shows.to grant of
        Audience.Everyone -> True
        Audience.ThatPlayer -> Foldable.any (\seat -> holder == Just seat) viewer
        Audience.Controller -> Foldable.any (\seat -> RowSource.controller row == Just seat) viewer
   in Foldable.any reaches (grantsShowing printed oid gs)

-- | CR 701.20a / 400.2: is this object revealed by a player effect, one showing
-- it to every player (Telepathy, Future Sight)? A grant showing it to fewer is a
-- look, whoever they are:
-- docs/decisions/whether-a-card-discarded-from-a-revealed-hand-is-revealed.md.
revealedByGrant :: [PlayerEffect.PrintedRow] -> ObjectId.ObjectId -> GameState.GameState -> Bool
revealedByGrant printed oid gs = Foldable.any ((== Audience.Everyone) . Shows.to . snd) (grantsShowing printed oid gs)

-- The player effects showing this object to anyone, each with the row it is on.
grantsShowing :: [PlayerEffect.PrintedRow] -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, Shows.Shows)]
grantsShowing printed oid gs = case Game.lookupObject oid gs of
  Nothing -> []
  Just obj ->
    let owner = Object.owner obj
        zone = Game.zoneOf oid gs
        -- CR 108.3, 110.2: a hidden card is its owner's, a permanent its controller's.
        holder = if zone == Just Zone.Battlefield then View.controllerOf oid gs else Just owner
        isTop = Game.shownTop owner gs == Just oid
        covers (row, grant) =
          Foldable.all (\f -> PlayerEffect.matchesObjectFrom row f oid gs) (Shows.matching grant) && case (Shows.cards grant, zone) of
            (ShownCards.Hand, Just Zone.Hand) -> not (Game.keptFaceDown oid gs) -- CR 121.8
            (ShownCards.TopOfLibrary, Just Zone.Library) -> isTop
            (ShownCards.FaceDownCreatures, Just Zone.Battlefield) -> Projection.isCreatureOf oid gs && not (Map.member oid (GameState.phasedOut gs)) -- CR 109.2, 702.26b
            (ShownCards.ExiledWithSource, Just Zone.Exile) -> PlayerEffect.inExiledPile row ExiledPile.OwnAbilities oid gs -- CR 607.2a
            _ -> False
     in -- Only the top card of a library can be shown, so skip the grants below it.
        if zone == Just Zone.Library && not isTop
          then []
          else filter covers (foldMap (\h -> PlayerEffect.shownGrantsGiven printed h gs) holder)
