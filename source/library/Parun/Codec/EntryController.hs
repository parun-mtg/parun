{-# LANGUAGE Safe #-}

module Parun.Codec.EntryController where

import qualified Parun.Codec.EntryDivision as EntryDivision
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.EntryController as EntryController

-- | CR 110.2a's readings: the player the effect instructs, each owner, the
-- control the effect states -- a named player's ("Under") or each owner's
-- ("Owner") -- or a division between two players.
codec :: Codec.Codec EntryController.EntryController
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Instructed" PlayerRef.codec EntryController.Instructed (\x -> case x of EntryController.Instructed y -> Just y; _ -> Nothing),
      Arm.nullary "EachOwner" EntryController.EachOwner,
      Arm.payload "Under" PlayerRef.codec (EntryController.Stated . Just) (\x -> case x of EntryController.Stated y -> y; _ -> Nothing),
      Arm.nullary "Owner" (EntryController.Stated Nothing),
      Arm.payload "Divided" EntryDivision.codec EntryController.Divided (\x -> case x of EntryController.Divided y -> Just y; _ -> Nothing)
    ]

tagOf :: EntryController.EntryController -> String
tagOf x = case x of
  EntryController.Instructed {} -> "Instructed"
  EntryController.EachOwner -> "EachOwner"
  EntryController.Stated (Just _) -> "Under"
  EntryController.Stated Nothing -> "Owner"
  EntryController.Divided {} -> "Divided"
