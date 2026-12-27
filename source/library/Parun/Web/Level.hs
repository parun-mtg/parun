{-# LANGUAGE Safe #-}

-- | What the host may show someone watching a game from no seat, a spectator
-- or the host itself (#13303).
module Parun.Web.Level where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Parun.Types.Viewpoint as Viewpoint

-- | Each level (CR 400.2), least first, with its value in a menu and its
-- label.
levels :: [(Viewpoint.Viewpoint, (String, String))]
levels =
  [ (Viewpoint.Public, ("public", "Public information")),
    (Viewpoint.EverySeat, ("hands", "Every player's hand")),
    (Viewpoint.Everything, ("everything", "Everything"))
  ]

-- | Whether a level shows something this one does not.
above :: Viewpoint.Viewpoint -> Viewpoint.Viewpoint -> Bool
above lower level = Foldable.elem level (drop 1 (dropWhile (/= lower) (fmap fst levels)))

-- | A level's label ('levels'); none for a seat's view.
name :: Viewpoint.Viewpoint -> Text.Text
name level = Text.pack (foldMap snd (List.lookup level levels))

-- | What a level holds and leaves out.
note :: Viewpoint.Viewpoint -> Text.Text
note level = Text.pack $ case level of
  Viewpoint.Seat _ -> ""
  Viewpoint.Public -> "No player's hand, library or face-down cards."
  Viewpoint.EverySeat -> "Each player's hand, and any other card that player may look at. No library in order."
  Viewpoint.Everything -> "Includes libraries in order and face-down cards."
