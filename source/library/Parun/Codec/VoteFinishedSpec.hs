{-# LANGUAGE Safe #-}

module Parun.Codec.VoteFinishedSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.VoteFinished as VoteFinished
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.VoteFinished as VoteFinished

spec :: (Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.VoteFinished" $ do
  -- A voter with no ballot, "up to one" declined.
  Spec.it s "MkVoteFinished, an open vote one voter abstained from" $
    CommonSpec.assertCodec
      s
      VoteFinished.codec
      ( VoteFinished.MkVoteFinished
          { VoteFinished.voters = Set.fromList [PlayerId.MkPlayerId 0, PlayerId.MkPlayerId 2],
            VoteFinished.ballots = Seq.singleton (Ballot.MkBallot {Ballot.voter = PlayerId.MkPlayerId 2, Ballot.choice = BallotChoice.ForWord (SlotName.MkSlotName (Text.pack "truth"))}),
            VoteFinished.secret = False
          }
      )
      " {\"voters\":[0,2],\"ballots\":[{\"voter\":2,\"choice\":{\"type\":\"ForWord\",\"value\":\"truth\"}}],\"secret\":false} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s VoteFinished.codec
