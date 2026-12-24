{-# LANGUAGE Safe #-}

-- | CR 123.3: the stickers a player has access to. Availability is computed,
-- never stored: a move to a hidden zone frees a sticker with no bookkeeping (CR
-- 123.5). Below Parun.Engine.Foresight, which asks what could be placed;
-- Parun.Engine.Sticker does the placing.
module Parun.Engine.StickerSupply where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.AbilitySticker as AbilitySticker
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PowerToughnessSticker as PowerToughnessSticker
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StickerSheet as StickerSheet

-- | CR 123.3a: every sticker on one sheet, by position.
refsOn :: PlayerId.PlayerId -> Natural.Natural -> StickerSheet.StickerSheet -> [StickerRef.StickerRef]
refsOn pid slot sheet =
  do
    kind <- [minBound .. maxBound]
    i <- takeWhile (Maybe.isJust . Game.sheetContent sheet kind) [0 ..]
    pure (StickerRef.MkStickerRef {StickerRef.owner = pid, StickerRef.sheet = slot, StickerRef.kind = kind, StickerRef.index = i})

-- | CR 123.3 / 123.2c: the stickers of these kinds on the player's chosen
-- sheets that are on no object they own, in any zone. CR 123.3 reads current
-- ownership, so a stickered card that changed owners frees its sticker, and CR
-- 730.4 puts main-game objects outside a subgame, so they use none up there.
-- Parun.StickerSpec's "CR 123.3 a stickered card changing owners" and "CR 730.4"
-- prove them.
available :: PlayerId.PlayerId -> Set.Set StickerKind.StickerKind -> GameState.GameState -> [StickerRef.StickerRef]
available pid kinds gs = case Map.lookup pid (GameState.players gs) of
  Nothing -> []
  Just player ->
    let used =
          Set.fromList
            ( do
                obj <- Map.elems (GameState.objects gs)
                Monad.guard (Object.owner obj == pid)
                p <- Foldable.toList (Object.stickers obj)
                pure (StickerPlacement.sticker p)
            )
        printed =
          do
            (slot, sheet) <- zip [0 :: Natural.Natural ..] (Foldable.toList (Player.stickerSheets player))
            Monad.guard (Set.member slot (Player.chosenStickerSheets player))
            ref <- refsOn pid slot sheet
            Monad.guard (Set.member (StickerRef.kind ref) kinds)
            pure ref
     in filter (\ref -> Set.notMember ref used) printed

-- | CR 123.3c / 107.17a: a sticker's ticket cost, printed on its sheet; a name
-- or art sticker has none.
ticketCost :: StickerRef.StickerRef -> GameState.GameState -> Natural.Natural
ticketCost ref gs = case Game.stickerContent ref gs of
  Just (StickerContent.Ability sticker) -> AbilitySticker.tickets sticker
  Just (StickerContent.PowerToughness sticker) -> PowerToughnessSticker.tickets sticker
  Just (StickerContent.Name _) -> 0
  Just StickerContent.Art -> 0
  Nothing -> 0

-- | CR 123.3 / 123.3c: the stickers `pid` may put on `oid`: `available`, less
-- each whose ticket cost is above `cap` and, unless the placement is free,
-- above the ticket counters of `oid`'s owner.
offered :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set StickerKind.StickerKind -> Maybe Natural.Natural -> Bool -> GameState.GameState -> [StickerRef.StickerRef]
offered pid oid kinds cap free gs =
  let owner = fmap Object.owner (Game.lookupObject oid gs)
      tickets = maybe 0 (Map.findWithDefault 0 PlayerCounterKind.Ticket . Player.counters) (owner >>= \o -> Map.lookup o (GameState.players gs))
      fits ref =
        let cost = ticketCost ref gs
         in maybe True (cost <=) cap && (free || cost <= tickets)
   in filter fits (available pid kinds gs)
