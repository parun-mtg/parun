{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureDestination where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.ConjureEntry as ConjureEntry
import qualified Parun.Codec.LibraryDepth as LibraryDepth
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry

-- | @Library@ and @Battlefield@ are 'Arm.optionalPayload': a conjure naming no
-- place in the library (Toralf\'s Disciple), or stating nothing about the
-- arrival, writes the bare tag. An explicit default still decodes, and
-- encodes back to the bare tag, the canonical spelling Parun.CardSpec's
-- corpus round trip holds every card file to.
codec :: Codec.Codec ConjureDestination.ConjureDestination
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Hand" ConjureDestination.Hand,
      Arm.optionalPayload "Library" LibraryDepth.codec ConjureDestination.Library (\x -> case x of ConjureDestination.Library y -> Just y; _ -> Nothing),
      Arm.nullary "Graveyard" ConjureDestination.Graveyard,
      Arm.nullary "Exile" (ConjureDestination.Exile False),
      Arm.nullary "ExileFaceDown" (ConjureDestination.Exile True),
      Arm.nullary "Command" ConjureDestination.Command,
      Arm.optionalPayload
        "Battlefield"
        ConjureEntry.codec
        (ConjureDestination.Battlefield . Maybe.fromMaybe ConjureEntry.defaultValue)
        ( \x -> case x of
            ConjureDestination.Battlefield entry
              | entry == ConjureEntry.defaultValue -> Just Nothing
              | otherwise -> Just (Just entry)
            _ -> Nothing
        )
    ]

-- | Total, which is what makes a new constructor an error here rather than a
-- silent @{}@ -- 'Arm.tagged' says why it takes this beside the arm list.
tagOf :: ConjureDestination.ConjureDestination -> String
tagOf x = case x of
  ConjureDestination.Hand -> "Hand"
  ConjureDestination.Library _ -> "Library"
  ConjureDestination.Graveyard -> "Graveyard"
  ConjureDestination.Battlefield _ -> "Battlefield"
  ConjureDestination.Exile False -> "Exile"
  ConjureDestination.Exile True -> "ExileFaceDown"
  ConjureDestination.Command -> "Command"
