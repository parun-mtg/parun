{-# LANGUAGE Safe #-}

module Parun.Codec.Modal where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Clause as Clause
import qualified Parun.Codec.Mode as Mode
import qualified Parun.Codec.ModeListing as ModeListing
import qualified Parun.Codec.ModeMemory as ModeMemory
import qualified Parun.Codec.ModeSelection as ModeSelection
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection

-- | CR 700.2 via Parun.Types.Modal's header: "A non-modal payload is one Mode
-- with ChooseExactly 1", so this is what a card that says nothing about modes
-- means.
defaultSelection :: ModeSelection.ModeSelection
defaultSelection = ModeSelection.ChooseExactly 1

-- | The at-least-one-mode invariant is 'Fields.objectWith''s check rather than a
-- field's: it reads the assembled record, and it is a rule of Magic rather than a
-- property of the wire, so it has no schema representation.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (Modal.Modal card ability)
codec cardCodec abilityCodec =
  let check m
        | Seq.null (Modal.modes m) = Left (Text.pack "modal has no modes")
        | not (pawprintsFit (Seq.length (Modal.modes m)) (Modal.selection m)) = Left (Text.pack "modal's pawprints do not match its modes")
        | otherwise = Right m
   in Fields.objectWith check $
        Modal.MkModal
          <$> Fields.required "modes" (Common.seq (Mode.codec cardCodec abilityCodec)) Modal.modes
          <*> Fields.defaulted "selection" defaultSelection ModeSelection.codec Modal.selection
          <*> Fields.defaulted "memory" ModeMemory.NoMemory ModeMemory.codec Modal.memory
          <*> Fields.defaulted "listing" ModeListing.Bulleted ModeListing.codec Modal.listing
          <*> Fields.defaulted "shared" Seq.empty (Common.seq (Clause.codec cardCodec abilityCodec)) Modal.shared

-- | CR 700.2i: a pawprint selection lists one weight per printed mode.
pawprintsFit :: Int -> ModeSelection.ModeSelection -> Bool
pawprintsFit count selection = case selection of
  ModeSelection.ChoosePawprints cp -> Seq.length (ChoosePawprints.pawprints cp) == count
  ModeSelection.ChooseInstead ci -> pawprintsFit count (ChooseInstead.ordinary ci) && pawprintsFit count (ChooseInstead.instead ci)
  _ -> True
